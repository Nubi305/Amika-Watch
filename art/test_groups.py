"""Tests for the grouped export in art/alive.py (art/MANIFEST.md "Groups"): the
picture cut into body and head (and front or back hair), so the runtime can move
her head on her shoulders.

Every image here is the synthetic cartoon of test_alive.py (numpy ellipses), never
a portrait (D-009). No model is loaded.
"""
import json
import sys
from pathlib import Path

import numpy as np
import pytest
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alive  # noqa: E402
from alive import Box, Ellipse, GroupMasks  # noqa: E402
from test_alive import HAIR, SKIN, _alive_set, _good_manifest, cartoon  # noqa: E402

TARGETS = {"watch-40": 240, "watch-49": 304, "phone": 1024}


def _head_mask(size=600):
    """The cartoon's head as a drawn mask: its hair and face ellipses."""
    s = size / 400
    return alive.ellipse_mask((size, size), [Ellipse(200 * s, 180 * s, 121 * s, 131 * s),
                                             Ellipse(200 * s, 200 * s, 86 * s, 96 * s)], 1e-6)


def _hair_masks(size=600):
    """Front hair: a fringe over the forehead. Back hair: the hair ellipse below the ears, outside the face."""
    s = size / 400
    yy, xx = np.mgrid[0:size, 0:size]
    hair = alive.ellipse_mask((size, size), [Ellipse(200 * s, 180 * s, 120 * s, 130 * s)], 1e-6) > 0.5
    face = alive.ellipse_mask((size, size), [Ellipse(200 * s, 200 * s, 85 * s, 95 * s)], 1e-6) > 0.5
    front = alive.ellipse_mask((size, size), [Ellipse(200 * s, 130 * s, 70 * s, 22 * s)], 1e-6)
    back = (hair & ~face & (yy > 215 * s)).astype(np.float64)
    return front, back


# ---------------------------------------------------------------- the pieces

def test_fill_holes_runs_colour_and_transparency_into_the_hole():
    pm = np.zeros((40, 40, 4))
    pm[20:] = (10, 200, 30, 255)                   # opaque below, nothing above
    known = np.ones((40, 40), bool)
    known[10:30, 10:30] = False
    out = alive.fill_holes(pm, known)
    assert np.array_equal(out[known], pm[known])   # known pixels are returned as given
    assert out[28, 20, 3] > 200 and abs(out[28, 20, 1] / out[28, 20, 3] * 255 - 200) < 2   # next to colour: that colour
    assert out[11, 20, 3] < 60                      # next to nothing: (nearly) nothing
    assert (np.diff(out[10:30, 20, 3]) >= -1e-6).all()   # and a smooth run between them
    # nothing known, or nothing missing: unchanged
    assert np.array_equal(alive.fill_holes(pm, np.zeros((40, 40), bool)), pm)
    assert np.array_equal(alive.fill_holes(pm, np.ones((40, 40), bool)), pm)


def test_a_cut_layer_over_the_rest_is_the_image_and_the_rest_is_filled():
    img, face, _ = cartoon(size=240)
    mask = _head_mask(240)
    layer, rest = alive.cut_layer(img, mask, band=6)
    back = alive.composite(rest, [alive.Patch(layer, 0, 0)])
    assert alive.visible_difference(back, img) <= 1
    solid = layer[:, :, 3] == 255
    eye = alive.regions_from_face(face).eye_left
    # the layer took the head: the eye is in it, and no longer in what is left
    assert solid[round(eye.cy), round(eye.cx)]
    assert np.abs(rest[round(eye.cy), round(eye.cx), :3].astype(int) - (70, 50, 120)).max() > 40
    # under the chin the rest is filled in, opaque (shoulders run on up behind the head)...
    assert rest[round(face.y2 + 4), round(face.cx), 3] == 255 and solid[round(face.y2 + 4), round(face.cx)]
    # ...and where there was only background behind the head it stays empty
    assert rest[round(face.y + 10), round(face.cx), 3] < 40
    # nothing transparent became visible
    assert (rest[:, :, 3][img[:, :, 3] == 0] == 0).all() and (layer[:, :, 3][img[:, :, 3] == 0] == 0).all()


def test_the_cut_through_the_picture_is_a_soft_band_and_the_silhouette_is_not():
    img, face, _ = cartoon(size=240)
    layer, rest = alive.cut_layer(img, alive.auto_head_mask(img, face), band=8)
    a = layer[:, :, 3]
    # along the neck line the layer's alpha falls off over several pixels, and the rest keeps those pixels
    column = a[:, round(face.cx) + 15]
    soft = np.nonzero((column > 0) & (column < 255))[0]
    assert len(soft) >= 4
    assert (rest[soft, round(face.cx) + 15, 3] == 255).all()
    # at the top of the hair (against nothing) there is no band: alpha is the image's own
    top = a[:, round(face.cx)]
    first = np.nonzero(top)[0][0]
    assert np.array_equal(top[first:first + 3], img[first:first + 3, round(face.cx), 3])


def test_auto_head_mask_takes_what_is_above_the_neck():
    img, face, regions = cartoon(size=400)
    m = alive.auto_head_mask(img, face)
    px, py = alive.neck_pivot(face)
    assert m[round(regions.eye_left.cy), round(regions.eye_left.cx)] == 1
    assert m[round(regions.mouth.cy), round(regions.mouth.cx)] == 1
    assert m[round(py) + 6, round(px)] == 0 and m[395, 200] == 0     # neck and shoulders stay
    assert m[5, 5] == 0                                              # nothing where nothing is drawn


def test_load_mask_reads_alpha_or_brightness_and_checks_the_size(tmp_path):
    white = np.zeros((20, 30, 4), np.uint8)
    white[5:10, 5:10] = 255
    white[:, :, 3] = 255
    Image.fromarray(white, "RGBA").save(tmp_path / "white.png")
    cut = np.zeros((20, 30, 4), np.uint8)
    cut[5:10, 5:10] = (0, 0, 0, 255)
    Image.fromarray(cut, "RGBA").save(tmp_path / "alpha.png")
    for name in ("white.png", "alpha.png"):
        m = alive.load_mask(tmp_path / name, (20, 30))
        assert m[7, 7] == 1 and m[0, 0] == 0 and m.sum() == 25, name
    with pytest.raises(ValueError, match="30x20"):
        alive.load_mask(tmp_path / "white.png", (40, 40))


# ---------------------------------------------------------------- export

@pytest.fixture(scope="module")
def sets(tmp_path_factory):
    """The synthetic set exported flat, with body and head, and with all four groups."""
    root = tmp_path_factory.mktemp("groups")
    a = _alive_set()
    front, back = _hair_masks()
    alive.export(a, root / "flat", TARGETS)
    two = alive.export(a, root / "two", TARGETS, groups=GroupMasks(_head_mask()))
    four = alive.export(a, root / "four", TARGETS, groups=GroupMasks(_head_mask(), front, back))
    return root, two, four


@pytest.mark.parametrize("target", TARGETS)
@pytest.mark.parametrize("kind", ["two", "four"])
def test_groups_compose_back_to_the_portrait_at_rest(sets, kind, target):
    """The check the brief names: within 2 levels (of 255), on every target."""
    root, _, _ = sets
    base = alive.load_rgba(root / "flat" / target / "base.png")
    rest = alive.render_groups(root / kind / target)
    assert alive.visible_difference(rest, base) <= alive.GROUP_REST_LEVELS


@pytest.mark.parametrize("target", TARGETS)
@pytest.mark.parametrize("kind", ["two", "four"])
def test_every_state_drawn_over_the_head_matches_the_flat_set(sets, kind, target):
    root, _, _ = sets
    for selection in ({"eyes": "closed"}, {"eyes": "half"}, {"mouth": "a"}, {"eyes": "closed", "mouth": "a"}):
        flat = alive.render_state(root / "flat" / target, selection)
        grouped = alive.render_groups(root / kind / target, selection)
        assert alive.visible_difference(grouped, flat) <= alive.GROUP_REST_LEVELS, selection
        # and the old way of drawing the same folder (base + patches) still gives the frame: an old runtime plays it
        assert alive.visible_difference(alive.render_state(root / kind / target, selection), flat) <= 3, selection


@pytest.mark.parametrize("kind, names", [("two", ["body", "head"]), ("four", ["body", "back_hair", "head", "front_hair"])])
def test_grouped_manifests_are_valid_and_name_the_groups(sets, kind, names):
    root, two, four = sets
    for target, m in (two if kind == "two" else four).items():
        folder = root / kind / target
        assert json.loads((folder / "manifest.json").read_text()) == m
        assert alive.validate_manifest({**m, "budget_bytes": None}, folder) == []
        assert [g["name"] for g in m["groups"]] == names
        side = m["canvas"]["width"]
        body = m["groups"][0]
        assert (body["x"], body["y"], body["width"], body["height"], body["follow"]) == (0, 0, side, side, 0.0)
        assert {g["name"]: g["follow"] for g in m["groups"]}["head"] == 1.0
        face = Box.from_dict(m["regions"]["face"])
        pivot = m["head"]["pivot"]
        assert abs(pivot["x"] - face.cx) <= 1 and face.y2 <= pivot["y"] <= face.y2 + 0.1 * face.h
        jaw = m["head"]["jaw"]
        mouth = m["layers"]["mouth"]["states"]["a"]
        assert jaw["cy"] - jaw["ry"] >= mouth["y"] + mouth["height"] / 2     # the jaw starts under the mouth
        assert 0 < jaw["drop"] <= 0.03 * face.h
        assert m["bytes_total"] == sum((folder / f).stat().st_size for f in alive.manifest_files(m))
        assert set(alive.manifest_files(m)) >= {g["file"] for g in m["groups"]} | {"base.png"}


@pytest.mark.parametrize("target", TARGETS)
def test_patches_lie_on_the_solid_head(sets, target):
    """A patch moves with the head, so none of it may be off the head layer's opaque part."""
    root, _, four = sets
    for kind in ("two", "four"):
        folder = root / kind / target
        m = json.loads((folder / "manifest.json").read_text())
        head = next(g for g in m["groups"] if g["name"] == "head")
        solid = alive._canvas(alive.Patch(alive.load_rgba(folder / head["file"]), head["x"], head["y"]),
                              (m["canvas"]["height"], m["canvas"]["width"]))[:, :, 3] == 255
        for layer in m["layers"].values():
            for e in layer["states"].values():
                if e.get("file"):
                    a = alive.load_rgba(folder / e["file"])[:, :, 3] > 0
                    assert solid[e["y"]:e["y"] + e["height"], e["x"]:e["x"] + e["width"]][a].all()


@pytest.mark.parametrize("target", TARGETS)
def test_the_body_has_no_head_and_is_filled_under_it(sets, target):
    root, two, _ = sets
    m = two[target]
    body = alive.load_rgba(root / "two" / target / "body.png")
    face = Box.from_dict(m["regions"]["face"])
    r = alive.regions_from_face(face)
    for e in (r.eye_left, r.eye_right):                      # no eyes left on the body
        assert np.abs(body[round(e.cy), round(e.cx), :3].astype(int) - (70, 50, 120)).max() > 40
    px, py = m["head"]["pivot"]["x"], m["head"]["pivot"]["y"]
    assert (body[round(py) - 3:round(py) + 3, round(px) - 6:round(px) + 6, 3] == 255).all()   # filled at the neck
    assert body[round(face.y + 0.1 * face.h), round(face.cx), 3] < 60                         # empty behind the forehead


@pytest.mark.parametrize("target", TARGETS)
def test_moving_the_head_moves_the_head_and_leaves_the_shoulders(sets, target):
    root, two, _ = sets
    m = two[target]
    side = m["canvas"]["width"]
    k = side / 240
    rest = alive.render_groups(root / "two" / target)
    moved = alive.render_groups(root / "two" / target, head=(4.0, 2.0 * k, 1.5 * k))
    face = Box.from_dict(m["regions"]["face"])
    changed = np.abs(moved.astype(int) - rest.astype(int)).max(axis=2) > 24
    shoulders = int(face.y2 + 0.12 * side)
    assert changed[:round(face.y2)].mean() > 0.01          # the head region changed
    assert not changed[shoulders:].any()                   # the shoulders did not
    # no hole opened between head and shoulders: the column under the chin is opaque all the way down
    assert (moved[round(face.cy):, round(face.cx), 3] == 255).all()
    # the eye moved with the head: it is where the head's transform puts it
    eye = alive.regions_from_face(face).eye_left
    px, py = m["head"]["pivot"]["x"], m["head"]["pivot"]["y"]
    t = np.radians(4.0)
    ex = px + (eye.cx - px) * np.cos(t) - (eye.cy - py) * np.sin(t) + 2.0 * k
    ey = py + (eye.cx - px) * np.sin(t) + (eye.cy - py) * np.cos(t) + 1.5 * k
    assert np.abs(moved[round(ey), round(ex), :3].astype(int) - (70, 50, 120)).max() < 30


def test_what_the_canvas_cropped_comes_with_the_head(sets):
    """The cartoon's hair runs off the top of the canvas. With the portrait at hand
    the head layer reaches past the canvas, so a head moved down shows hair there, not a straight cut."""
    root, two, _ = sets
    m = two["watch-40"]
    head = next(g for g in m["groups"] if g["name"] == "head")
    assert head["y"] < 0 and head["y"] >= -alive.group_margin(240)
    moved = alive.render_groups(root / "two" / "watch-40", head=(0.0, 0.0, 6.0))
    top = moved[0:4, 100:140]
    assert (top[:, :, 3] == 255).all() and np.abs(top[:, :, :3].astype(int) - HAIR).max() < 12


def test_follow_shares_put_front_hair_ahead_and_back_hair_behind(sets):
    _, _, four = sets
    follow = {g["name"]: g["follow"] for g in four["phone"]["groups"]}
    assert follow["back_hair"] < follow["head"] < follow["front_hair"] and follow["body"] == 0


# ---------------------------------------------------------------- the group command

def _write_inputs(tmp_path, a):
    Image.fromarray(a.base, "RGBA").save(tmp_path / "portrait.png")
    Image.fromarray((np.dstack([_head_mask()] * 3) * 255).astype(np.uint8), "RGB").save(tmp_path / "head.png")
    return f"{a.face.x},{a.face.y},{a.face.w},{a.face.h}"


def test_group_command_upgrades_an_exported_set_in_place(tmp_path, capsys):
    a = _alive_set()
    alive.export(a, tmp_path / "set", {"watch-40": 240, "watch-46": 308})
    flat = {t: alive.render_state(tmp_path / "set" / t, {"eyes": "closed"}) for t in ("watch-40", "watch-46")}
    face = _write_inputs(tmp_path, a)
    assert alive.main(["group", str(tmp_path / "set"), "--face", face, "--portrait", str(tmp_path / "portrait.png"),
                       "--head-mask", str(tmp_path / "head.png")]) == 0
    report = json.loads(capsys.readouterr().out)[str(tmp_path / "set")]
    for t in ("watch-40", "watch-46"):
        folder = tmp_path / "set" / t
        m = json.loads((folder / "manifest.json").read_text())
        assert alive.validate_manifest({**m, "budget_bytes": None}, folder) == []
        assert report[t]["rest_error"] <= alive.GROUP_REST_LEVELS and report[t]["dropped_patch_pixels"] == {}
        assert report[t]["margin"] == alive.group_margin(m["canvas"]["width"])
        assert report[t]["bytes_total"] == m["bytes_total"] > report[t]["bytes_before"]
        assert alive.visible_difference(alive.render_groups(folder, {"eyes": "closed"}), flat[t]) <= 2
    # run again on the grouped set: the same result (it is not cut twice)
    assert alive.main(["group", str(tmp_path / "set"), "--face", face, "--portrait", str(tmp_path / "portrait.png"),
                       "--head-mask", str(tmp_path / "head.png")]) == 0
    again = json.loads(capsys.readouterr().out)[str(tmp_path / "set")]
    assert again["watch-40"]["rest_error"] <= alive.GROUP_REST_LEVELS
    assert alive.visible_difference(alive.render_groups(tmp_path / "set" / "watch-40", {"eyes": "closed"}),
                                    flat["watch-40"]) <= 2


def test_group_command_with_nothing_but_the_set_cuts_from_the_face_box(tmp_path, capsys):
    alive.export(_alive_set(), tmp_path / "set", {"watch-40": 240})
    base = alive.load_rgba(tmp_path / "set" / "watch-40" / "base.png")
    assert alive.main(["group", str(tmp_path / "set")]) == 0
    out = capsys.readouterr()
    r = json.loads(out.out)[str(tmp_path / "set")]["watch-40"]
    assert r["rest_error"] <= alive.GROUP_REST_LEVELS and r["margin"] == 0 and r["groups"] == ["body", "head"]
    # the cartoon's hair is cropped by the canvas: the command says what that costs
    assert r["head_pixels_cut_at_the_canvas_edge"] > 0 and "straight cut" in out.err
    assert alive.visible_difference(alive.render_groups(tmp_path / "set" / "watch-40"), base) <= alive.GROUP_REST_LEVELS


def test_group_command_refuses_what_it_cannot_place(tmp_path, capsys):
    a = _alive_set()
    alive.export(a, tmp_path / "set", {"watch-40": 240})
    face = _write_inputs(tmp_path, a)
    before = (tmp_path / "set" / "watch-40" / "manifest.json").read_text()
    # a mask without the face box; a missing file; a folder with no set; a repo path (D-009)
    assert alive.main(["group", str(tmp_path / "set"), "--head-mask", str(tmp_path / "head.png")]) == 2
    assert alive.main(["group", str(tmp_path / "set"), "--face", face, "--head-mask", str(tmp_path / "no.png")]) == 2
    assert alive.main(["group", str(tmp_path / "empty"), "--face", face]) == 2
    assert alive.main(["group", str(alive.ART_DIR / "set")]) == 2
    # a portrait that is not this set's
    other = a.base.copy()
    other[:, :, :3] = 255 - other[:, :, :3]
    Image.fromarray(other, "RGBA").save(tmp_path / "other.png")
    assert alive.main(["group", str(tmp_path / "set"), "--face", face, "--portrait", str(tmp_path / "other.png")]) == 2
    assert "do not give this set's base" in capsys.readouterr().err
    # a mask of another size
    Image.new("L", (10, 10), 255).save(tmp_path / "small.png")
    assert alive.main(["group", str(tmp_path / "set"), "--face", face, "--portrait", str(tmp_path / "portrait.png"),
                       "--head-mask", str(tmp_path / "small.png")]) == 2
    assert (tmp_path / "set" / "watch-40" / "manifest.json").read_text() == before     # nothing was written


def test_quantized_groups_are_smaller_and_say_so(tmp_path, capsys):
    a = _alive_set()
    alive.export(a, tmp_path / "p", {"watch-40": 240}, groups=GroupMasks(_head_mask()))
    alive.export(a, tmp_path / "q", {"watch-40": 240}, quantize_watch=True, groups=GroupMasks(_head_mask()))
    size = lambda d: json.loads((tmp_path / d / "watch-40" / "manifest.json").read_text())["bytes_total"]  # noqa: E731
    assert size("q") < size("p")


# ---------------------------------------------------------------- the manifest

def _grouped_manifest():
    m = _good_manifest()
    m["groups"] = [{"name": "body", "file": "body.png", "x": 0, "y": 0, "width": 240, "height": 240, "follow": 0.0},
                   {"name": "head", "file": "head.png", "x": 20, "y": -12, "width": 200, "height": 190, "follow": 1.0}]
    m["head"] = {"pivot": {"x": 120.0, "y": 181.5},
                 "jaw": {"cx": 120.0, "cy": 171.0, "rx": 42.0, "ry": 30.0, "drop": 3.1}}
    return m


@pytest.mark.parametrize("change, msg", [
    (lambda m: m["groups"].pop(1), "'head' is required"),
    (lambda m: m["groups"].pop(0), "'body' is required"),
    (lambda m: m["groups"].reverse(), "order"),
    (lambda m: m["groups"].append({"name": "tail", "file": "tail.png", "x": 0, "y": 0, "width": 4, "height": 4}), "unknown group"),
    (lambda m: m["groups"][0].update(width=200), "whole canvas"),
    (lambda m: m["groups"][1].update(y=-60), "leaves"),
    (lambda m: m["groups"][1].update(follow=3), "follow"),
    (lambda m: m["groups"][1].update(file=None), "needs a file"),
    (lambda m: m.pop("head"), "head.pivot"),
    (lambda m: m["head"].update(pivot={"x": 500, "y": 10}), "head.pivot"),
    (lambda m: m["head"]["jaw"].update(rx=0), "head.jaw"),
    (lambda m: m["head"]["jaw"].update(drop=60), "head.jaw"),
    (lambda m: m.update(groups={"body": {}}), "must be a list"),
])
def test_validate_manifest_catches_bad_groups(change, msg):
    m = _grouped_manifest()
    assert alive.validate_manifest(m) == []
    change(m)
    assert any(msg in p for p in alive.validate_manifest(m)), alive.validate_manifest(m)


def test_a_manifest_without_groups_is_still_valid_and_the_jaw_is_optional():
    assert alive.validate_manifest(_good_manifest()) == []
    m = _grouped_manifest()
    m["head"].pop("jaw")
    assert alive.validate_manifest(m) == []


def test_every_manifest_md_example_is_valid():
    """art/MANIFEST.md's examples are the contract with the runtime: each must validate."""
    text = (Path(alive.ART_DIR) / "MANIFEST.md").read_text(encoding="utf-8")
    blocks = [b.split("```", 1)[0] for b in text.split("```json")[1:]]
    assert len(blocks) >= 2
    for block in blocks:
        m = json.loads(block)
        assert alive.validate_manifest(m) == [], m.get("groups")
    assert any("groups" in json.loads(b) for b in blocks)
