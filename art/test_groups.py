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


def _solid(img):
    """The picture as the groups are cut from it: near-solid alpha inside it made solid (alive.solidify)."""
    return alive.solidify(img)[0]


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
    assert alive.visible_difference(rest, _solid(base)) <= alive.GROUP_REST_LEVELS
    # against the base as it was: only near-solid alpha differs, by at most what solidify raised it
    assert alive.visible_difference(rest, base) <= alive.GROUP_REST_LEVELS + 255 - alive.SOLID_ALPHA


@pytest.mark.parametrize("target", TARGETS)
@pytest.mark.parametrize("kind", ["two", "four"])
def test_every_state_drawn_over_the_head_matches_the_flat_set(sets, kind, target):
    root, _, _ = sets
    for selection in ({"eyes": "closed"}, {"eyes": "half"}, {"mouth": "a"}, {"eyes": "closed", "mouth": "a"}):
        flat = alive.render_state(root / "flat" / target, selection)
        grouped = alive.render_groups(root / kind / target, selection)
        assert alive.visible_difference(grouped, _solid(flat)) <= alive.GROUP_REST_LEVELS, selection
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
        assert alive.visible_difference(alive.render_groups(folder, {"eyes": "closed"}), _solid(flat[t])) <= 2
    # run again on the grouped set: the same result (it is not cut twice)
    assert alive.main(["group", str(tmp_path / "set"), "--face", face, "--portrait", str(tmp_path / "portrait.png"),
                       "--head-mask", str(tmp_path / "head.png")]) == 0
    again = json.loads(capsys.readouterr().out)[str(tmp_path / "set")]
    assert again["watch-40"]["rest_error"] <= alive.GROUP_REST_LEVELS
    assert alive.visible_difference(alive.render_groups(tmp_path / "set" / "watch-40", {"eyes": "closed"}),
                                    _solid(flat["watch-40"])) <= 2


def test_group_command_with_nothing_but_the_set_cuts_from_the_face_box(tmp_path, capsys):
    alive.export(_alive_set(), tmp_path / "set", {"watch-40": 240})
    base = alive.load_rgba(tmp_path / "set" / "watch-40" / "base.png")
    assert alive.main(["group", str(tmp_path / "set")]) == 0
    out = capsys.readouterr()
    r = json.loads(out.out)[str(tmp_path / "set")]["watch-40"]
    assert r["rest_error"] <= alive.GROUP_REST_LEVELS and r["margin"] == 0 and r["groups"] == ["body", "head"]
    # the cartoon's hair is cropped by the canvas: the command says what that costs
    assert r["head_pixels_cut_at_the_canvas_edge"] > 0 and "straight cut" in out.err
    assert alive.visible_difference(alive.render_groups(tmp_path / "set" / "watch-40"),
                                    _solid(base)) <= alive.GROUP_REST_LEVELS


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
    (lambda m: m["head"].update(max_turn_deg=0), "max_turn_deg"),
    (lambda m: m["head"].update(max_turn_deg=9), "max_turn_deg"),
    (lambda m: m["head"].update(max_turn_deg="2"), "max_turn_deg"),
    (lambda m: m["head"].update(max_turn_deg=2.0), "seam_turn_deg"),             # more than 1.8 without bands
    (lambda m: m["head"].update(max_turn_deg=2.0, seam_turn_deg=3.0), "seam_turn_deg"),
    (lambda m: m["head"].update(seam_turn_deg=0), "seam_turn_deg must be"),
    (lambda m: m["groups"].insert(1, {**m["groups"][1], "name": "hair_band_7"}), "unknown group"),
    (lambda m: m.update(groups=m["groups"][:1] + [{**m["groups"][1], "name": n} for n in ("hair_band_1", "hair_band_2")]
                        + m["groups"][1:]), "order"),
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



# ---------------------------------------------------------------- a real matte, a feathered mask, the turn cap

def _soft_matte_set():
    """The synthetic set as a real matte gives it: alpha tops out at 254, nowhere 255."""
    a = _alive_set()
    cap = lambda img: np.dstack([img[:, :, :3], np.minimum(img[:, :, 3], 254)]).astype(np.uint8)  # noqa: E731
    a.base = cap(a.base)
    for states in a.states.values():
        for p in states.values():
            if p is not None:
                p.rgba[:, :, 3] = np.minimum(p.rgba[:, :, 3], 254)
    return a


def test_a_soft_matte_that_tops_out_at_254_keeps_every_patch(tmp_path, capsys):
    """The lead's finding on real art: with alpha never 255 every patch was dropped and the tool still exited 0."""
    a = _soft_matte_set()
    assert a.base[:, :, 3].max() == 254
    alive.export(a, tmp_path / "set", {"watch-40": 240, "phone": 1024})
    face = _write_inputs(tmp_path, a)
    assert alive.main(["group", str(tmp_path / "set"), "--face", face, "--portrait", str(tmp_path / "portrait.png"),
                       "--head-mask", str(tmp_path / "head.png")]) == 0
    report = json.loads(capsys.readouterr().out)[str(tmp_path / "set")]
    for t in ("watch-40", "phone"):
        r = report[t]
        m = json.loads((tmp_path / "set" / t / "manifest.json").read_text())
        assert r["lost_states"] == [] and r["failed"] == [], r
        assert all(v <= alive.DROP_LIMIT for v in r["dropped_share"].values()), r["dropped_share"]
        assert m["layers"]["eyes"]["states"]["closed"]["file"] and m["layers"]["mouth"]["states"]["a"]["file"]
        assert 1 <= r["solidified_levels"] <= 255 - alive.SOLID_ALPHA and r["rest_error"] <= alive.GROUP_REST_LEVELS
        flat = alive.load_rgba(tmp_path / "set" / t / "base.png")
        assert alive.visible_difference(alive.render_groups(tmp_path / "set" / t), _solid(flat)) <= alive.GROUP_REST_LEVELS


def test_the_tool_fails_when_a_required_state_or_much_of_a_patch_is_dropped(tmp_path, capsys):
    a = _alive_set()
    alive.export(a, tmp_path / "set", {"watch-40": 240})
    face = _write_inputs(tmp_path, a)
    # a head mask that stops above the mouth: the mouth moves with the body, so its patch cannot move with the head
    _, _, regions = cartoon(size=600)
    yy = np.mgrid[0:600, 0:600][0]
    cut = _head_mask() * (yy < regions.mouth.cy - 1.2 * regions.mouth.ry)
    Image.fromarray((np.dstack([cut] * 3) * 255).astype(np.uint8), "RGB").save(tmp_path / "short.png")
    assert alive.main(["group", str(tmp_path / "set"), "--face", face, "--portrait", str(tmp_path / "portrait.png"),
                       "--head-mask", str(tmp_path / "short.png")]) == 1
    out = capsys.readouterr()
    r = json.loads(out.out)[str(tmp_path / "set")]["watch-40"]
    assert any(f.startswith("mouth.a") for f in r["failed"]) and r["dropped_share"]["mouth.a"] > alive.DROP_LIMIT
    assert "FAIL" in out.err and "mouth.a" in out.err
    # a head mask that holds only the hair: no patch lies on it, and a required state is lost whole
    hair_only = _head_mask() * (yy < regions.eye_left.cy - 3 * regions.eye_left.ry)
    Image.fromarray((np.dstack([hair_only] * 3) * 255).astype(np.uint8), "RGB").save(tmp_path / "hair.png")
    alive.export(a, tmp_path / "set2", {"watch-40": 240})
    assert alive.main(["group", str(tmp_path / "set2"), "--face", face, "--portrait", str(tmp_path / "portrait.png"),
                       "--head-mask", str(tmp_path / "hair.png")]) == 1
    r = json.loads(capsys.readouterr().out)[str(tmp_path / "set2")]["watch-40"]
    assert {"eyes.closed", "mouth.a"} <= set(r["lost_states"])
    assert any("eyes.closed was dropped whole" in f for f in r["failed"])


def test_under_a_feathered_head_edge_the_body_keeps_its_own_pixels():
    """Only the head's solid part is filled in under it: where the mask is feathered the body keeps the picture."""
    img, face, _ = cartoon(size=400)
    yy = np.mgrid[0:400, 0:400][0].astype(np.float64)
    neck = face.y2 - 10
    feather = np.clip((neck + 8 - yy) / 16, 0, 1)                    # 1 above the neck, 0 sixteen px lower
    mask = _head_mask(400) * feather
    g = alive.cut_groups(img, face, GroupMasks(mask))
    body = g.layers["body"].rgba
    head = alive._canvas(g.layers["head"], img.shape[:2])
    soft = (mask > 0.02) & (mask < 0.98) & (img[:, :, 3] == 255)
    assert soft.sum() > 500
    assert np.array_equal(body[soft], img[soft])                    # the body keeps the picture under the feather
    filled = np.any(body != img, axis=2) & (img[:, :, 3] > 0)
    assert (head[:, :, 3][filled] == 255).all()                      # and is filled in only under the solid head
    assert g.rest_error <= alive.GROUP_REST_LEVELS


def test_max_turn_is_written_and_can_be_set(tmp_path, capsys):
    a = _alive_set()
    alive.export(a, tmp_path / "set", {"watch-40": 240}, groups=GroupMasks(_head_mask()))
    m = json.loads((tmp_path / "set" / "watch-40" / "manifest.json").read_text())
    assert m["head"]["max_turn_deg"] == alive.MAX_TURN_DEG == 1.8
    assert alive.main(["group", str(tmp_path / "set"), "--max-turn-deg", "9"]) == 2
    assert "--max-turn-deg" in capsys.readouterr().err
    assert alive.main(["group", str(tmp_path / "set"), "--max-turn-deg", "1.2"]) == 0
    m = json.loads((tmp_path / "set" / "watch-40" / "manifest.json").read_text())
    assert m["head"]["max_turn_deg"] == 1.2


# ---------------------------------------------------------------- long hair across the cut

def _strands(size=600):
    """Two strands of long hair hanging from the sides of the head to the shoulders, as a mask."""
    s = size / 400
    yy, xx = np.mgrid[0:size, 0:size]
    return (((np.abs(xx - 97.5 * s) < 15.5 * s) | (np.abs(xx - 302.5 * s) < 15.5 * s))
            & (yy > 140 * s) & (yy < 392 * s)).astype(np.float64)


OUTLINE = (60, 20, 30)


def _long_hair_set(bare=False):
    """The synthetic set with textured long hair crossing the head cut (and the shoulders). bare: the shoulders
    are skin with a dark outline, and the outline runs on under the hair, across the bands."""
    a = _alive_set()
    if bare:
        s = 600 / 400
        base = a.base.copy()
        shoulders = (np.abs(base[:, :, :3].astype(int) - (90, 110, 170)).max(axis=2) <= 6) & (base[:, :, 3] == 255)
        free = shoulders | (base[:, :, 3] == 0)              # not the face, not the hair
        outer = alive.ellipse_mask((600, 600), [Ellipse(200 * s, 340 * s, 152 * s, 72 * s)], 1e-6) > 0.5
        inner = alive.ellipse_mask((600, 600), [Ellipse(200 * s, 340 * s, 149 * s, 69 * s)], 1e-6) > 0.5
        base[free & outer & ~inner] = (*OUTLINE, 255)
        base[free & inner] = (*SKIN, 255)
        a.base = base
    strands = _strands()[..., None]
    rng = np.random.default_rng(7)
    tex = np.array(Image.fromarray(rng.integers(0, 256, (600, 600), dtype=np.uint8)).resize((600, 600)))
    tex = alive.box_blur(tex.astype(np.float64), 2)
    colour = np.clip(np.array(HAIR)[None, None, :] + (tex[..., None] - 128) * 1.2, 0, 255)

    def paint(img):
        out = img.copy()
        out[:, :, :3] = np.rint(img[:, :, :3] * (1 - strands) + colour * strands).astype(np.uint8)
        out[:, :, 3] = np.maximum(img[:, :, 3], (strands[:, :, 0] * 255).astype(np.uint8))
        return out

    a.base = paint(a.base)
    for states in a.states.values():
        for p in states.values():
            if p is not None:      # the patches are the face's; the strands lie outside them
                assert not (alive._canvas(p, (600, 600))[:, :, 3] > 0)[_strands() > 0].any()
    return a


def block_motion(rest, moved, x0, x1, y0, y1, half=8, reach=(24, 48)):
    """Each row's movement (dx, dy) between two renders: for rows y0..y1, a window
    2*half+1 rows high over columns x0..x1 of `rest`, found in `moved` by least
    squares within +-reach px, sub-pixel by a parabola through the best fit."""
    grey = lambda im: (im[:, :, :3].astype(np.float64) @ (0.3, 0.59, 0.11)) * im[:, :, 3] / 255  # noqa: E731
    r, m = grey(rest), grey(moved)
    rx, ry = reach
    cost = np.full((y1 - y0, 2 * ry + 1, 2 * rx + 1), np.inf)
    ref = r[y0 - half:y1 + half, x0:x1]
    pad = half + max(rx, ry)
    m = np.pad(m, pad)
    for j, dx in enumerate(range(-rx, rx + 1)):
        for i, dy in enumerate(range(-ry, ry + 1)):
            shifted = m[pad + y0 - half + dy:pad + y1 + half + dy, pad + x0 + dx:pad + x1 + dx]
            c = np.concatenate([[0], np.cumsum(((shifted - ref) ** 2).sum(axis=1))])
            cost[:, i, j] = c[2 * half + 1:] - c[:-(2 * half + 1)]

    def fit(lo, mid, hi):
        den = lo - 2 * mid + hi
        return 0.0 if not np.isfinite(den) or abs(den) < 1e-12 else 0.5 * (lo - hi) / den

    out = []
    for c in cost:
        i, j = np.unravel_index(np.argmin(c), c.shape)
        fy = fit(c[i - 1, j], c[i, j], c[i + 1, j]) if 0 < i < c.shape[0] - 1 else 0.0
        fx = fit(c[i, j - 1], c[i, j], c[i, j + 1]) if 0 < j < c.shape[1] - 1 else 0.0
        out.append((j - rx + fx, i - ry + fy))
    return np.array(out)


def hair_jumps(folder, degrees=5.0, rows=8):
    """Where the long hair's movement jumps when the head turns +-degrees: the
    left strand rendered at rest and turned, its movement found row by row
    (block_motion), and the change over `rows` rows at each local peak above
    2 px, top to bottom (one per band boundary, or one at the head cut), px."""
    m = json.loads((folder / "manifest.json").read_text())
    side = m["canvas"]["width"]
    crop_box = alive.portrait_box(_alive_set().face)      # the strands are drawn on the 600 px stand-in
    k = side / crop_box.w
    cx = (97.5 * 1.5 - crop_box.x) * k
    x0, x1 = round(cx - 8 * k), round(cx + 8 * k)
    y0, y1 = round((343 - crop_box.y) * k), side - 14
    rest = alive.render_groups(folder)
    worst = None
    for sign in (1, -1):
        d = block_motion(rest, alive.render_groups(folder, head=(sign * degrees, 0.0, 0.0)), x0, x1, y0, y1,
                         reach=(round(10 * k), round(20 * k)))
        step = np.hypot(*(d[rows:] - d[:-rows]).T)
        peaks = []
        for y in np.argsort(-step):
            if step[y] < 2:
                break
            if all(abs(y - q) > 3 * rows for q in peaks):
                peaks.append(int(y))
        jumps = [round(float(step[y]), 1) for y in sorted(peaks)]
        if worst is None or max(jumps, default=0) > max(worst, default=0):
            worst = jumps
    return worst


@pytest.fixture(scope="module")
def long_hair(tmp_path_factory):
    root = tmp_path_factory.mktemp("long_hair")
    a = _long_hair_set()
    t = {"phone": 1024}
    alive.export(a, root / "none", t, groups=GroupMasks(_head_mask()))
    alive.export(a, root / "bands", t, groups=GroupMasks(_head_mask(), hair=_strands()), hair_bands=4)
    alive.export(_long_hair_set(bare=True), root / "bare", t, groups=GroupMasks(_head_mask(), hair=_strands()),
                 hair_bands=4)
    return root


def test_long_hair_is_cut_into_bands_that_follow_less_further_down(long_hair):
    folder = long_hair / "bands" / "phone"
    m = json.loads((folder / "manifest.json").read_text())
    assert alive.validate_manifest({**m, "budget_bytes": None}, folder) == []
    names = [e["name"] for e in m["groups"]]
    assert names == ["body", "hair_band_4", "hair_band_3", "hair_band_2", "hair_band_1", "head"]
    assert [e["follow"] for e in m["groups"]] == [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]
    base = alive.load_rgba(long_hair / "none" / "phone" / "base.png")
    assert alive.visible_difference(alive.render_groups(folder), _solid(base)) <= alive.GROUP_REST_LEVELS


def test_hair_bands_make_the_jump_across_the_cut_smaller(long_hair):
    """The lead's check: long hair crossing the cut, rendered at +-5 degrees, the largest jump at each boundary."""
    without = hair_jumps(long_hair / "none" / "phone")
    banded = hair_jumps(long_hair / "bands" / "phone")
    print(f"jumps over 8 rows at +-5 deg on phone (1024 px), top to bottom: no bands {without} px, 4 bands {banded} px")
    assert max(without) > 20                                        # one hard step at the head cut
    assert len(banded) >= 4 and max(banded) < 0.25 * max(without)   # a step at each boundary, each a fifth or so



def _left_strand(folder):
    """The left strand on this target: its centre column, half width and the rows it hangs over, px."""
    side = json.loads((folder / "manifest.json").read_text())["canvas"]["width"]
    crop_box = alive.portrait_box(_alive_set().face)
    k = side / crop_box.w
    return (97.5 * 1.5 - crop_box.x) * k, 15.5 * 1.5 * k, k


def test_under_the_bands_the_body_keeps_the_hair_and_no_outline_shows(long_hair):
    """The lead's finding on real art: hair over bare shoulders showed a jagged dark line when the head turned (the
    fill under the bands did not redraw the shoulder's outline). The body now keeps the picture under the bands."""
    folder = long_hair / "bare" / "phone"
    m = json.loads((folder / "manifest.json").read_text())
    assert [e["name"] for e in m["groups"]][1:5] == ["hair_band_4", "hair_band_3", "hair_band_2", "hair_band_1"]
    base = alive.load_rgba(folder / "base.png")
    rest = alive.render_groups(folder)
    assert alive.visible_difference(rest, _solid(base)) <= alive.GROUP_REST_LEVELS
    body = alive.load_rgba(folder / "body.png")
    cx, half, k = _left_strand(folder)
    strand = (slice(round((380 - 120) * k), 1010), slice(round(cx - half + 2), round(cx + half - 2)))
    head = next(e for e in m["groups"] if e["name"] == "head")
    head = alive._canvas(alive.Patch(alive.load_rgba(folder / head["file"]), head["x"], head["y"]), base.shape[:2])
    # below the head's solid part the body keeps the hair itself, not a fill
    keep = (base[strand][:, :, 3] == 255) & (head[strand][:, :, 3] < 255)
    assert keep.mean() > 0.8 and np.array_equal(body[strand][keep], base[strand][keep])
    for degrees in (1.8, -1.8, 5.0, -5.0):
        moved = alive.render_groups(folder, head=(degrees, 0.0, 0.0))[strand].astype(int)
        dark = (np.abs(moved[:, :, :3] - OUTLINE).max(axis=2) <= 30).sum()
        assert dark == 0, f"{dark} outline pixels show through the hair at {degrees} degrees"


def test_the_doubling_under_a_band_is_a_few_pixels(long_hair):
    """A band moves over a copy of itself: how far apart they get is the band's own movement, measured on the
    rendered strand over the bands' rows. It grows with the turn and with the distance from the neck."""
    folder = long_hair / "bare" / "phone"
    cx, half, k = _left_strand(folder)
    cut = round((375 - 120) * k)           # the head cut at the strand, in this canvas (below_the_cut on the stand-in)
    rest = alive.render_groups(folder)
    out = {}
    for degrees in (1.8, 5.0):
        worst = 0.0
        for sign in (1, -1):
            d = block_motion(rest, alive.render_groups(folder, head=(sign * degrees, 0.0, 0.0)),
                             round(cx - 8 * k), round(cx + 8 * k), cut + 20, 1000, reach=(round(10 * k), round(20 * k)))
            worst = max(worst, float(np.hypot(*d.T).max()))
        out[degrees] = round(worst, 1)
    print(f"doubling under the bands, phone (1024 px): at 1.8 deg {out[1.8]} px, at 5 deg {out[5.0]} px")
    assert out[1.8] < 0.45 * out[5.0] + 1          # in proportion to the turn: the 1.8 degree cap keeps it small


def test_hair_bands_are_asked_for_and_the_tool_says_to_check_them(tmp_path, capsys):
    a = _long_hair_set()
    alive.export(a, tmp_path / "set", {"watch-40": 240})
    face = _write_inputs(tmp_path, a)
    Image.fromarray((np.dstack([_strands()] * 3) * 255).astype(np.uint8), "RGB").save(tmp_path / "hair.png")
    args = ["group", str(tmp_path / "set"), "--face", face, "--portrait", str(tmp_path / "portrait.png"),
            "--head-mask", str(tmp_path / "head.png"), "--hair-mask", str(tmp_path / "hair.png")]
    assert alive.main(args) == 2                              # a hair mask alone: no bands by default
    assert "--hair-bands" in capsys.readouterr().err
    assert alive.main(args + ["--hair-bands", "4"]) == 0
    out = capsys.readouterr()
    assert "check them turned" in out.err
    assert json.loads(out.out)[str(tmp_path / "set")]["watch-40"]["groups"][1:5] == [
        "hair_band_4", "hair_band_3", "hair_band_2", "hair_band_1"]


# ---------------------------------------------------------------- the turn cap and the seam check

def test_the_default_turn_is_the_players_default():
    """The 1.8 the tool writes is the 1.8 the players use when a manifest leaves head.max_turn_deg out."""
    swift = (Path(__file__).parent.parent / "AmikaCore/Sources/AmikaCore/AliveManifest.swift").read_text()
    assert f"public static let defaultMaxTurn = {alive.MAX_TURN_DEG}\n" in swift


def test_without_bands_there_is_no_seam_check_and_the_turn_stays(long_hair):
    folder = long_hair / "none" / "phone"
    m = json.loads((folder / "manifest.json").read_text())
    assert alive.seam_turn_limit(folder) is None and "seam_turn_deg" not in m["head"]
    assert m["head"]["max_turn_deg"] == alive.MAX_TURN_DEG
    assert any("seam_turn_deg" in p for p in alive.validate_manifest(
        {**m, "budget_bytes": None, "head": {**m["head"], "max_turn_deg": 2.0}}, folder))


def test_the_seam_check_lets_bands_turn_a_little_further(long_hair):
    """A band slides r * follow * angle over the hair left under it; the check allows the turn at which no band slides
    further than the head's cut slides over the hair at 1.8 degrees. Measured on the rendered strand, as in the
    doubling test: at the allowed turn the band moves no further than the head does at the cut at 1.8."""
    out = {}
    for name in ("bands", "bare"):
        folder = long_hair / name / "phone"
        m = json.loads((folder / "manifest.json").read_text())
        seam = m["head"]["seam_turn_deg"]
        assert seam == alive.seam_turn_limit(folder)
        assert alive.MAX_TURN_DEG < seam < 3                  # bands help a little: the copy under them slides
        assert m["head"]["max_turn_deg"] == alive.MAX_TURN_DEG  # the default is written, not the allowance
        ok = {**m, "budget_bytes": None, "head": {**m["head"], "max_turn_deg": seam}}
        assert alive.validate_manifest(ok, folder) == []
        over = {**ok, "head": {**m["head"], "max_turn_deg": round(seam + 0.1, 1)}}
        assert any("seam_turn_deg" in p for p in alive.validate_manifest(over, folder))
        out[name] = seam
    folder = long_hair / "bare" / "phone"
    cx, half, k = _left_strand(folder)
    cut = round((375 - 120) * k)
    rest = alive.render_groups(folder)

    def moved(degrees, y0, y1):
        worst = 0.0
        for sign in (1, -1):
            d = block_motion(rest, alive.render_groups(folder, head=(sign * degrees, 0.0, 0.0)),
                             round(cx - 8 * k), round(cx + 8 * k), y0, y1, reach=(round(10 * k), round(20 * k)))
            worst = max(worst, float(np.hypot(*d.T).max()))
        return worst

    head_at_cut = moved(alive.MAX_TURN_DEG, cut - 40, cut - 4)     # the head just above its cut, at 1.8 degrees
    bands_at_seam = moved(out["bare"], cut + 20, 1000)            # the bands below it, at the allowed turn
    print(f"seam check on phone (1024 px): allows {out}; at that turn the bands slide {bands_at_seam:.1f} px, "
          f"the head at its cut at 1.8 deg {head_at_cut:.1f} px")
    assert bands_at_seam <= head_at_cut + 1.5


def test_a_larger_turn_needs_bands_and_their_seam_check(tmp_path, capsys):
    a = _long_hair_set()
    alive.export(a, tmp_path / "set", {"watch-40": 240})
    face = _write_inputs(tmp_path, a)
    Image.fromarray((np.dstack([_strands()] * 3) * 255).astype(np.uint8), "RGB").save(tmp_path / "hair.png")
    args = ["group", str(tmp_path / "set"), "--face", face, "--portrait", str(tmp_path / "portrait.png"),
            "--head-mask", str(tmp_path / "head.png")]
    manifest = tmp_path / "set" / "watch-40" / "manifest.json"
    assert alive.main(args + ["--max-turn-deg", "2"]) == 2               # no bands: refused before anything is cut
    assert "--hair-bands" in capsys.readouterr().err
    banded = args + ["--hair-mask", str(tmp_path / "hair.png"), "--hair-bands", "4"]
    assert alive.main(banded + ["--max-turn-deg", "2"]) == 0
    head = json.loads(manifest.read_text())["head"]
    assert head["max_turn_deg"] == 2 and head["seam_turn_deg"] >= 2
    capsys.readouterr()
    assert alive.main(banded + ["--max-turn-deg", "5"]) == 1              # more than the check allows
    err = capsys.readouterr().err
    assert "FAIL" in err and f"it allows {head['seam_turn_deg']:g}" in err
    head = json.loads(manifest.read_text())["head"]
    assert head["max_turn_deg"] == alive.MAX_TURN_DEG                      # the safe turn is written instead
    assert alive.validate_manifest({**json.loads(manifest.read_text()), "budget_bytes": None}) == []
