"""Tests for the full-body target (art/MANIFEST.md "Full body"): her whole body on a
tall canvas, head to toe, the head never cut off, with an optional skirt group that
sways. Every picture here is test_alive.py's synthetic cartoon on a drawn body
(numpy ellipses), never a portrait or likeness (D-009). No model is loaded.
"""
import json
import sys
from pathlib import Path

import numpy as np
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alive  # noqa: E402
from alive import Box, Ellipse, GroupMasks  # noqa: E402
from test_alive import _paint, cartoon  # noqa: E402

W, H = 700, 1800          # the source picture
TOP = 120                 # where the cartoon head's square starts
SKIRT = (200, 60, 80)


def figure(eyes="open", mouth="closed"):
    """A standing figure: the cartoon head on a body, a skirt and two legs. Returns (rgba, face box, skirt mask)."""
    head, face, _ = cartoon(size=600, eyes=eyes, mouth=mouth)
    img = np.zeros((H, W, 4), np.uint8)
    _paint(img, Ellipse(350, 900, 60, 520), (240, 215, 200))          # legs, as one long shape behind the rest
    _paint(img, Ellipse(350, 820, 150, 260), (90, 110, 170))          # body
    skirt = np.zeros((H, W))
    sk = alive.ellipse_mask((H, W), [Ellipse(350, 1060, 190, 170)], 1e-6)
    skirt = np.where(np.arange(H)[:, None] >= 940, sk, 0.0)
    m = skirt[..., None]
    img[:, :, :3] = np.rint(img[:, :, :3] * (1 - m) + np.array(SKIRT) * m).astype(np.uint8)
    img[:, :, 3] = np.maximum(img[:, :, 3], np.rint(skirt * 255).astype(np.uint8))
    # the head over the body, at (50, TOP)
    x0, y0 = 50, TOP
    a = head[:, :, 3:4].astype(np.float64) / 255
    region = img[y0:y0 + 600, x0:x0 + 600]
    region[:, :, :3] = np.rint(region[:, :, :3] * (1 - a) + head[:, :, :3] * a).astype(np.uint8)
    region[:, :, 3] = np.maximum(region[:, :, 3], head[:, :, 3])
    return img, Box(face.x + x0, face.y + y0, face.w, face.h), skirt


def full_set():
    base, face, skirt = figure()
    closed, _, _ = figure(eyes="closed")
    talk, _, _ = figure(mouth="a")
    regions = alive.regions_from_face(face)
    eyes_m = alive.ellipse_mask(base.shape[:2], regions.layer_ellipses("eyes"), 0.35)
    mouth_m = alive.ellipse_mask(base.shape[:2], regions.layer_ellipses("mouth"), 0.35)
    s = alive.AliveSet(method="layers", base=base, face=face,
                       states={"eyes": {"open": None, "closed": alive.make_patch(closed, eyes_m)},
                               "mouth": {"closed": None, "a": alive.make_patch(talk, mouth_m)}},
                       credits=["test"])
    return s, skirt


@pytest.fixture(scope="module")
def exported(tmp_path_factory):
    out = tmp_path_factory.mktemp("full")
    s, skirt = full_set()
    head = alive.auto_head_mask(s.base, s.face)
    manifests = alive.export(s, out, alive.FULL_TARGETS, groups=GroupMasks(head=head, skirt=skirt))
    return out / "phone-full", manifests["phone-full"], s


def test_the_canvas_is_tall_and_keeps_her_proportions(exported):
    folder, m, s = exported
    assert m["canvas"]["width"] == 1080
    box, height = alive.full_body_box(s.base, 1080)
    assert m["canvas"]["height"] == height > 1080
    # Never squashed: the source frame and the canvas have the same aspect (x and y scale alike).
    assert abs(box.h / box.w - height / 1080) < 0.002
    ys, xs = np.nonzero(s.base[:, :, 3] > 8)
    assert box.x < xs.min() and box.x2 > xs.max() and box.y < ys.min() and box.y2 > ys.max()


def test_her_whole_body_is_inside_with_room_above_her_hair(exported):
    folder, m, _ = exported
    base = alive.load_rgba(folder / "base.png")
    rows = np.nonzero((base[:, :, 3] > 8).any(axis=1))[0]
    cols = np.nonzero((base[:, :, 3] > 8).any(axis=0))[0]
    h, w = base.shape[:2]
    assert rows.min() >= 0.04 * h                    # her hair never touches the top
    assert rows.max() < h - 1 and cols.min() > 0 and cols.max() < w - 1
    fb = m["full_body"]
    assert fb["head_top_y"] == rows.min() and fb["feet_y"] == rows.max() + 1
    assert fb["head_top_y"] < m["regions"]["face"]["y"] < fb["waist_y"] < fb["feet_y"]


def test_the_waist_is_the_skirts_top(exported):
    folder, m, s = exported
    box = Box.from_dict(m["source_box"])
    expected = (940 - box.y) * 1080 / box.w
    assert abs(m["full_body"]["waist_y"] - expected) <= 2


def test_groups_include_a_swaying_skirt_and_draw_back_the_base(exported):
    folder, m, _ = exported
    names = [g["name"] for g in m["groups"]]
    assert names[:2] == ["body", "skirt"] and "head" in names
    skirt = m["groups"][1]
    assert skirt["follow"] == 0 and skirt["sway_deg"] == alive.SKIRT_SWAY_DEG
    assert abs(skirt["sway_pivot"]["y"] - skirt["y"]) < 1e-6
    assert alive.validate_manifest({**m, "budget_bytes": None}, folder) == []
    base = alive.load_rgba(folder / "base.png")
    assert alive.visible_difference(alive.render_groups(folder), alive.solidify(base)[0]) <= alive.GROUP_REST_LEVELS


def test_the_head_is_never_clipped_when_it_turns(exported):
    folder, m, _ = exported
    head = next(g for g in m["groups"] if g["name"] == "head")
    assert head["y"] > 0                             # its whole picture lies on the canvas
    turn = m["head"]["max_turn_deg"]
    r = np.hypot(head["width"], head["height"])
    assert head["y"] - r * np.sin(np.radians(turn)) > 0


def test_patches_are_cut_on_the_tall_canvas(exported):
    folder, m, s = exported
    for layer, state in (("eyes", "closed"), ("mouth", "a")):
        e = m["layers"][layer]["states"][state]
        assert e["file"] and 0 <= e["y"] < m["full_body"]["waist_y"]


def test_validate_refuses_a_broken_full_body(exported):
    _, m, _ = exported
    bad = json.loads(json.dumps(m))
    bad["full_body"]["head_top_y"] = 0
    assert any("full_body" in x for x in alive.validate_manifest({**bad, "budget_bytes": None}))
    bad = json.loads(json.dumps(m))
    del bad["full_body"]
    assert any("needs full_body" in x for x in alive.validate_manifest({**bad, "budget_bytes": None}))
    bad = json.loads(json.dumps(m))
    bad["groups"][1]["sway_deg"] = 20
    assert any("sway_deg" in x for x in alive.validate_manifest({**bad, "budget_bytes": None}))
    sq = json.loads(json.dumps(m))
    sq["target"] = "phone"
    assert any("1024 px canvas" in x for x in alive.validate_manifest({**sq, "budget_bytes": None}))


def test_square_targets_are_unchanged():
    s, _ = full_set()
    box, size = alive.target_frame("phone", 1024, s.face, s.base)
    assert box == alive.portrait_box(s.face) and size == (1024, 1024)
    assert "phone-full" not in alive.TARGETS        # a head-and-shoulders run never makes a full-body set


def test_the_full_body_stand_in_asks_for_head_to_toe(capsys):
    import standin
    assert standin.main(["--full-body", "--dry-run"]) == 0
    out = json.loads(capsys.readouterr().out)
    assert "full body" in out["prompt"] and "upper body" not in out["prompt"]
    assert out["size"] == list(standin.FULL_SIZE) and out["out"].endswith("standin_full.png")
    assert standin.main(["--dry-run"]) == 0
    assert "upper body" in json.loads(capsys.readouterr().out)["prompt"]
