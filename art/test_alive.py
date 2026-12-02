"""Tests for art/alive.py: patches, compositing, the judges (pixels outside the
mask, seams, eye openness), framing, export and the manifest.

Every image here is synthetic: a cartoon face drawn by the test with numpy
(ellipses), never a portrait. No model is loaded.
"""
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alive  # noqa: E402
from alive import Box, Ellipse, Patch  # noqa: E402

SKIN = (250, 222, 205)
HAIR = (120, 80, 140)


def _paint(img, ell, color, feather=1e-6):
    m = alive.ellipse_mask(img.shape[:2], [ell], feather)[..., None]
    img[:, :, :3] = np.rint(img[:, :, :3] * (1 - m) + np.array(color) * m).astype(np.uint8)
    img[:, :, 3] = np.maximum(img[:, :, 3], np.rint(m[:, :, 0] * 255).astype(np.uint8))


def cartoon(size=400, eyes="open", mouth="closed", seed=0):
    """A transparent canvas with a cartoon head: hair, face, two eyes, a mouth.
    Returns (rgba, face box, Regions as drawn)."""
    rng = np.random.default_rng(seed)
    img = np.zeros((size, size, 4), np.uint8)
    s = size / 400
    _paint(img, Ellipse(200 * s, 180 * s, 120 * s, 130 * s), HAIR)
    _paint(img, Ellipse(200 * s, 340 * s, 150 * s, 70 * s), (90, 110, 170))      # shoulders
    _paint(img, Ellipse(200 * s, 200 * s, 85 * s, 95 * s), SKIN)
    # a little texture so gradients are not all zero
    noise = rng.integers(-3, 4, img[:, :, :3].shape)
    img[:, :, :3] = np.clip(img[:, :, :3].astype(int) + noise * (img[:, :, 3:4] > 0), 0, 255).astype(np.uint8)
    face = Box(round(120 * s), round(120 * s), round(160 * s), round(160 * s))
    regions = alive.regions_from_face(face)
    for e in (regions.eye_left, regions.eye_right):
        if eyes == "open":
            _paint(img, Ellipse(e.cx, e.cy, e.rx * 0.8, e.ry * 0.85), (255, 255, 255))
            _paint(img, Ellipse(e.cx, e.cy + e.ry * 0.05, e.rx * 0.45, e.ry * 0.8), (70, 50, 120))
            _paint(img, Ellipse(e.cx, e.cy - e.ry * 0.8, e.rx * 0.85, e.ry * 0.12), (30, 20, 30))
        elif eyes == "half":
            _paint(img, Ellipse(e.cx, e.cy + e.ry * 0.2, e.rx * 0.8, e.ry * 0.4), (255, 255, 255))
            _paint(img, Ellipse(e.cx, e.cy + e.ry * 0.25, e.rx * 0.45, e.ry * 0.35), (70, 50, 120))
            _paint(img, Ellipse(e.cx, e.cy - e.ry * 0.15, e.rx * 0.85, e.ry * 0.12), (30, 20, 30))
        else:  # closed: only the lash line
            _paint(img, Ellipse(e.cx, e.cy + e.ry * 0.3, e.rx * 0.85, e.ry * 0.1), (30, 20, 30))
    m = regions.mouth
    if mouth == "a":
        _paint(img, Ellipse(m.cx, m.cy, m.rx * 0.6, m.ry * 0.8), (150, 40, 60))
    else:
        _paint(img, Ellipse(m.cx, m.cy, m.rx * 0.6, m.ry * 0.12), (150, 70, 80))
    return img, face, regions


# ---------------------------------------------------------------- patches

def test_pixels_outside_the_mask_equal_the_base_exactly():
    rng = np.random.default_rng(1)
    base = rng.integers(0, 256, (120, 160, 4), dtype=np.uint8)
    base[:, :, 3] = 255
    edited = rng.integers(0, 256, base.shape, dtype=np.uint8)
    edited[:, :, 3] = 255
    mask = alive.ellipse_mask(base.shape[:2], [Ellipse(80, 60, 30, 20)], 0.3)
    patch = alive.make_patch(edited, mask)
    frame = alive.composite(base, [patch])
    assert alive.pixels_changed_outside(base, frame, [patch]) == 0
    # and the patch did change the inside
    assert (frame != base).any(axis=2)[mask > 0.99].mean() > 0.9
    # fully opaque patch pixels are the edited pixels exactly
    full = mask >= 1.0
    assert np.array_equal(frame[full], edited[full])


def test_patch_is_trimmed_to_the_mask():
    mask = np.zeros((50, 60))
    mask[10:20, 30:45] = 1
    p = alive.make_patch(np.full((50, 60, 4), 200, np.uint8), mask, pad=0)
    assert p.box == Box(30, 10, 15, 10)
    assert alive.make_patch(np.zeros((5, 5, 4), np.uint8), np.zeros((5, 5))) is None


def test_composite_keeps_transparent_base_transparent_outside():
    base = np.zeros((20, 20, 4), np.uint8)
    p = Patch(np.full((4, 4, 4), 255, np.uint8), 8, 8)
    out = alive.composite(base, [p])
    assert out[:, :, 3].sum() == 16 * 255
    # a patch hanging off the canvas is clipped, not an error
    out2 = alive.composite(base, [Patch(np.full((4, 4, 4), 255, np.uint8), 18, -2)])
    assert out2[:2, 18:, 3].min() == 255 and out2[:, :18].sum() == 0


# ---------------------------------------------------------------- seams

def test_seam_ratio_passes_a_feathered_matching_edit_and_fails_a_hard_mismatch():
    base, _, regions = cartoon()
    closed, _, _ = cartoon(eyes="closed")
    eyes = regions.layer_ellipses("eyes")
    good = alive.make_patch(closed, alive.ellipse_mask(base.shape[:2], eyes, 0.35))
    frame = alive.composite(base, [good])
    assert alive.seam_ratio(base, frame, good) <= alive.SEAM_MAX_RATIO

    # a hard-edged patch whose colour does not match the skin around it
    wrong = closed.copy()
    wrong[:, :, :3] = np.clip(wrong[:, :, :3].astype(int) - 70, 0, 255).astype(np.uint8)
    bad = alive.make_patch(wrong, alive.ellipse_mask(base.shape[:2], eyes, 1e-6))
    assert alive.seam_ratio(base, alive.composite(base, [bad]), bad) > alive.SEAM_MAX_RATIO


# ---------------------------------------------------------------- eye openness

def test_eye_openness_orders_open_half_closed():
    open_, _, regions = cartoon(eyes="open")
    half, _, _ = cartoon(eyes="half")
    closed, _, _ = cartoon(eyes="closed")
    for eye in (regions.eye_left, regions.eye_right):
        assert alive.eye_openness(open_, open_, eye) == 1.0
        c = alive.eye_openness(open_, closed, eye)
        h = alive.eye_openness(open_, half, eye)
        assert c <= alive.CLOSED_EYE_MAX_RATIO and c < h < 1.0  # half is not judged, only ordered


def test_eye_openness_ignores_bangs_over_the_eye():
    open_, _, regions = cartoon(eyes="open")
    closed, _, _ = cartoon(eyes="closed")
    e = regions.eye_left
    for img in (open_, closed):  # the same hair strands over the top of the eye in both
        _paint(img, Ellipse(e.cx, e.cy - e.ry * 1.3, e.rx * 1.1, e.ry * 0.7), HAIR)
    assert alive.eye_openness(open_, closed, e) <= alive.CLOSED_EYE_MAX_RATIO


def test_eye_openness_on_bare_skin_is_one():
    img = np.zeros((100, 100, 4), np.uint8)
    img[:, :] = (*SKIN, 255)
    assert alive.eye_openness(img, img, Ellipse(50, 40, 15, 10)) == 1.0


def test_skin_tone_reads_below_the_box():
    img, _, regions = cartoon()
    assert np.allclose(alive.skin_tone(img, regions.eye_left.box()), SKIN, atol=4)


# ---------------------------------------------------------------- regions

def test_regions_from_face_sit_inside_the_face_and_in_order():
    face = Box(100, 100, 200, 200)
    r = alive.regions_from_face(face)
    for e in (r.eye_left, r.eye_right, r.mouth, r.brow_left, r.cheek_right):
        b = e.box()
        assert face.x <= b.x and b.x2 <= face.x2 and face.y <= b.y and b.y2 <= face.y2
    assert r.brow_left.cy < r.eye_left.cy < r.cheek_left.cy < r.mouth.cy
    assert r.eye_left.cx < face.cx < r.eye_right.cx


def test_regions_round_trip_and_partial_override():
    r = alive.regions_from_face(Box(10, 20, 100, 100))
    assert alive.Regions.from_dict(json.loads(json.dumps(r.to_dict()))) == r
    d = {"face": {"x": 10, "y": 20, "width": 100, "height": 100},
         "mouth": {"cx": 60, "cy": 101, "rx": 9, "ry": 5}}
    r2 = alive.Regions.from_dict(d)
    assert r2.mouth == Ellipse(60, 101, 9, 5) and r2.eye_left == r.eye_left


def test_regions_scale():
    r = alive.regions_from_face(Box(0, 0, 100, 100)).scaled(2, 10, 20)
    assert r.face == Box(10, 20, 200, 200)


def test_changed_box_finds_the_edit_and_ignores_specks():
    a = np.zeros((80, 80, 4), np.uint8)
    b = a.copy()
    b[30:40, 20:50] = 200
    b[5, 70] = 255  # a single speck
    assert alive.changed_box(a, b) == Box(20, 30, 30, 10)
    assert alive.changed_box(a, a) is None


def test_ellipse_for_box_holds_the_edge_midpoints_and_only_grazes_the_corners():
    b = Box(10, 10, 40, 20)
    hard = alive.ellipse_mask((100, 100), [alive.ellipse_for_box(b, margin=1.25)], 1e-6)
    assert hard[10, 10] > 0 and hard[29, 49] > 0          # inside the outline at margin 1.25
    # With the margins and feathers pose.py uses, a feathered mask covers the edge
    # midpoints and leaves the corners (almost) bare: what the docstring says.
    soft = alive.ellipse_mask((100, 100), [alive.ellipse_for_box(b, margin=1.15)], 0.35)
    assert soft[20, 10] > 0.5 and soft[10, 30] > 0.5
    assert soft[10, 10] < 0.05 and soft[29, 49] < 0.05


def test_box_mask_covers_the_box_corner_to_corner():
    b = Box(10, 12, 40, 20)
    m = alive.box_mask((60, 80), b, 4)
    assert (m[b.y:b.y2, b.x:b.x2] == 1).all()                         # corners included
    assert m[b.y - 5, b.x + 5] == 0 and m[b.y + 5, b.x2 + 4] == 0       # gone 4 px outside
    assert 0 < m[b.y - 2, b.x + 5] < 1                                  # soft in between
    assert m.min() >= 0 and m.max() <= 1


def test_detect_face_refuses_an_unpinned_cascade(tmp_path):
    f = tmp_path / "cascade.xml"
    f.write_text("<opencv_storage/>")
    with pytest.raises(ValueError, match="sha256"):
        alive.detect_face(np.zeros((10, 10, 3), np.uint8), f)


# ---------------------------------------------------------------- images

def test_matte_white_removes_only_the_border_connected_background():
    rgb = np.full((60, 60, 3), 255, np.uint8)
    rgb[10:50, 10:50] = (200, 150, 150)
    rgb[25:35, 25:35] = 255  # white inside the character (an eye) stays
    out = alive.matte_white(rgb)
    assert out[0, 0, 3] == 0 and out[30, 30, 3] == 255 and out[15, 15, 3] == 255


def test_resize_has_no_dark_fringe_on_transparent_edges():
    img = np.zeros((64, 64, 4), np.uint8)   # transparent black outside
    img[16:48, 16:48] = (255, 255, 255, 255)
    small = alive.resize(img, (16, 16))
    edge = small[(small[:, :, 3] > 0) & (small[:, :, 3] < 255)]
    assert len(edge) and edge[:, :3].min() >= 250


def test_crop_pads_with_transparency():
    img = np.full((10, 10, 4), 255, np.uint8)
    c = alive.crop(img, Box(-5, -5, 10, 10))
    assert c[:5, :5, 3].max() == 0 and c[5:, 5:, 3].min() == 255


def test_laplacian_variance_prefers_sharp():
    img, face, _ = cartoon()
    blurred = alive.resize(alive.resize(img, (100, 100)), (400, 400))
    assert alive.laplacian_variance(img, face) > alive.laplacian_variance(blurred, face)


def test_drift_outside_ignores_the_face_and_counts_the_rest():
    img, face, _ = cartoon()
    inside = img.copy()
    inside[face.y + 5:face.y + 20, face.x + 5:face.x + 20, :3] = 0
    assert alive.drift_outside(img, inside, face) == 0.0
    outside = img.copy()
    outside[340:360, 150:250, :3] = 0
    assert alive.drift_outside(img, outside, face) > 0


# ---------------------------------------------------------------- framing

def test_tha_framing_puts_the_face_where_tha_expects_it():
    face = Box(300, 200, 260, 260)
    fr = alive.tha_framing(face)
    assert fr.scale * face.w == pytest.approx(alive.THA_FACE_WIDTH)
    assert face.cx * fr.scale + fr.dx == pytest.approx(alive.THA_FACE_CENTER[0])
    assert face.cy * fr.scale + fr.dy == pytest.approx(alive.THA_FACE_CENTER[1])
    # the scaled face lies inside the 192 px box (160, 32) THA's face morpher redraws
    x0 = face.x * fr.scale + fr.dx
    y0 = face.y * fr.scale + fr.dy
    assert 160 <= x0 and x0 + alive.THA_FACE_WIDTH <= 352 and 32 <= y0 and y0 + alive.THA_FACE_WIDTH <= 224


def test_apply_framing_moves_pixels():
    img = np.zeros((100, 100, 4), np.uint8)
    img[40:60, 40:60] = 255
    out = alive.apply_framing(img, alive.Framing(2.0, 56.0, 6.0), size=256)
    assert out.shape == (256, 256, 4)
    ys, xs = np.nonzero(out[:, :, 3] > 128)
    assert abs(xs.mean() - (50 * 2 + 56)) < 2 and abs(ys.mean() - (50 * 2 + 6)) < 2


def test_watch_sides():
    assert alive.WATCH_SIDES["watch-40"] == 240  # spec 4.5's size on the smallest Watch
    assert set(alive.WATCH_SIDES) == {f"watch-{n}" for n in (40, 41, 42, 44, 45, 46, 49)}
    assert all(v % 2 == 0 and 240 <= v <= 320 for v in alive.WATCH_SIDES.values())
    assert alive.TARGETS["phone"] == 1024


# ---------------------------------------------------------------- export + manifest

def _alive_set():
    base, face, regions = cartoon(size=600)
    closed, _, _ = cartoon(size=600, eyes="closed")
    half, _, _ = cartoon(size=600, eyes="half")
    talk, _, _ = cartoon(size=600, mouth="a")
    eyes_m = alive.ellipse_mask(base.shape[:2], regions.layer_ellipses("eyes"), 0.35)
    mouth_m = alive.ellipse_mask(base.shape[:2], regions.layer_ellipses("mouth"), 0.35)
    return alive.AliveSet(
        method="layers", base=base, face=face,
        states={"eyes": {"open": None, "closed": alive.make_patch(closed, eyes_m),
                         "half": alive.make_patch(half, eyes_m)},
                "mouth": {"closed": None, "a": alive.make_patch(talk, mouth_m)}},
        credits=["test"])


def test_export_writes_valid_manifests_and_renders_states(tmp_path):
    a = _alive_set()
    targets = {"watch-40": 240, "phone": 1024}
    manifests = alive.export(a, tmp_path, targets)
    for t, side in targets.items():
        folder = tmp_path / t
        m = json.loads((folder / "manifest.json").read_text())
        assert m == manifests[t]
        assert alive.validate_manifest(m, folder) == []
        assert m["canvas"] == {"width": side, "height": side}
        assert m["layers"]["eyes"]["states"]["open"] == {"file": None}
        # emotions only name states this set has
        assert m["emotions"]["talking"] == {"eyes": "open", "mouth": "a"}
        assert m["emotions"]["happy"] == {}  # this set has no happy_closed or smile: the defaults show
        base = alive.load_rgba(folder / "base.png")
        closed = alive.render_state(folder, {"eyes": "closed"})
        e = m["layers"]["eyes"]["states"]["closed"]
        patch = Patch(alive.load_rgba(folder / e["file"]), e["x"], e["y"])
        assert alive.pixels_changed_outside(base, closed, [patch]) == 0
        assert (closed != base).any()
        # unknown or missing states fall back to the layer default (= base here)
        assert np.array_equal(alive.render_state(folder, {"eyes": "surprised"}), base)
    assert manifests["watch-40"]["bytes_total"] < alive.WATCH_BUDGET_BYTES
    assert manifests["phone"]["budget_bytes"] is None


def test_export_keeps_eye_closure_at_watch_size(tmp_path):
    alive.export(_alive_set(), tmp_path, {"watch-40": 240})
    r = alive.measure(tmp_path / "watch-40")
    assert all(x <= alive.CLOSED_EYE_MAX_RATIO for x in r["closed_openness"])
    assert r["sequence_drift_outside_face"] == 0.0 and r["sharpness_face"] > 0


def _full_size_frame(a, patches, side):
    """The judged result: composite at working size, then crop and resize to the target."""
    full = alive.composite(a.base, patches)
    return alive.resize(alive.crop(full, alive.portrait_box(a.face)), (side, side))


@pytest.mark.parametrize("target, side", [("watch-40", 240), ("watch-46", 308), ("phone", 1024)])
def test_exported_patch_composites_to_the_downscaled_full_size_frame(tmp_path, target, side):
    """Review B1: the exported patch drawn once over the exported base must be the
    full-size composite brought to that size, not the mask applied twice."""
    a = _alive_set()
    alive.export(a, tmp_path, {target: side})
    folder = tmp_path / target
    for layer, state in (("eyes", "closed"), ("eyes", "half"), ("mouth", "a")):
        want = _full_size_frame(a, [a.states[layer][state]], side).astype(np.int16)
        got = alive.render_state(folder, {layer: state}).astype(np.int16)
        err = np.abs(got - want).max(axis=2)
        assert err.max() <= alive.EXPORT_MAX_ERROR, (target, layer, state, int(err.max()))


def test_exported_closed_eye_is_as_closed_as_the_downscaled_frame(tmp_path):
    a = _alive_set()
    alive.export(a, tmp_path, {"watch-40": 240})
    folder = tmp_path / "watch-40"
    base = alive.load_rgba(folder / "base.png")
    r = alive.regions_from_face(alive.face_in_portrait(240))
    want = _full_size_frame(a, [a.states["eyes"]["closed"]], 240)
    got = alive.render_state(folder, {"eyes": "closed"})
    for eye in (r.eye_left, r.eye_right):
        assert abs(alive.eye_openness(base, got, eye) - alive.eye_openness(base, want, eye)) <= 0.02


def test_scaled_patch_on_a_transparent_base_keeps_its_own_colour(tmp_path):
    """Where the base is transparent the patch colour cannot be solved from the
    frame; the resized layer's colour is used and the result still matches."""
    a = _alive_set()
    a.base = a.base.copy()
    a.base[:] = 0
    alive.export(a, tmp_path, {"watch-40": 240})
    want = _full_size_frame(a, [a.states["eyes"]["closed"]], 240).astype(np.int16)
    got = alive.render_state(tmp_path / "watch-40", {"eyes": "closed"}).astype(np.int16)
    assert np.abs(got - want)[:, :, 3].max() <= 2
    vis = want[:, :, 3] > 64
    assert np.abs(got - want)[vis].max() <= 12


def test_export_writes_sequences(tmp_path):
    a = _alive_set()
    a.method = "pose"
    heads = [{"yaw": 0.1, "pitch": 0.0, "roll": -0.05}, {"yaw": 0.0, "pitch": 0.0, "roll": 0.0},
             {"yaw": -0.1, "pitch": 0.02, "roll": 0.05}]
    a.sequences = {"sway": {"fps": 12, "loop": True, "head": heads,
                            "frames": [a.states["eyes"]["closed"], None, a.states["mouth"]["a"]]}}
    assert "sequences" not in alive.export(a, tmp_path / "w", {"watch-40": 240})["watch-40"]
    m = alive.export(a, tmp_path, {"watch-40": 240}, watch_sequences=True)["watch-40"]
    frames = m["sequences"]["sway"]["frames"]
    # an unchanged frame keeps its time slot (file null) and every frame carries its head pose
    assert [f["file"] for f in frames] == ["seq_sway_00.png", None, "seq_sway_02.png"]
    assert [f["head"] for f in frames] == heads
    assert alive.validate_manifest(m, tmp_path / "watch-40") == []
    assert alive.measure(tmp_path / "watch-40")["sequence_drift_outside_face"] == 0.0


def test_quantized_watch_export_is_smaller(tmp_path):
    a = _alive_set()
    plain = alive.export(a, tmp_path / "p", {"watch-40": 240})["watch-40"]["bytes_total"]
    q = alive.export(a, tmp_path / "q", {"watch-40": 240}, quantize_watch=True)["watch-40"]["bytes_total"]
    assert q < plain


def _good_manifest():
    return {"schema": alive.SCHEMA, "target": "watch-40", "method": "layers",
            "canvas": {"width": 240, "height": 240}, "base": "base.png", "pivot": {"x": 0.5, "y": 0.92},
            "layers": {"eyes": {"default": "open", "states": {"open": {"file": None},
                                                              "closed": {"file": "eyes_closed.png", "x": 80,
                                                                         "y": 90, "width": 80, "height": 30}}},
                       "mouth": {"default": "closed", "states": {"closed": {"file": None},
                                                                 "a": {"file": "mouth_a.png", "x": 110, "y": 140,
                                                                       "width": 20, "height": 12}}}},
            "emotions": {"idle": {"eyes": "open", "mouth": "closed"}},
            "bytes_total": 1000, "budget_bytes": alive.WATCH_BUDGET_BYTES, "credits": []}


@pytest.mark.parametrize("change, msg", [
    (lambda m: m.update(schema="x"), "schema"),
    (lambda m: m["layers"]["eyes"]["states"]["closed"].update(x=200), "leaves"),
    (lambda m: m["layers"]["eyes"]["states"].update(wink={"file": None}), "unknown state"),
    (lambda m: m["layers"].pop("mouth"), "layer 'mouth' is required"),
    (lambda m: m["layers"]["eyes"]["states"].pop("closed"), "state eyes.closed is required"),
    (lambda m: m["layers"]["mouth"]["states"].pop("a"), "state mouth.a is required"),
    (lambda m: m.update(bytes_total=200_000), "budget"),
    (lambda m: m["emotions"].update(sad={"eyes": "half"}), "emotion sad"),
    (lambda m: m.update(bytes_total=300_000), "budget"),
    (lambda m: m.update(target="watch-41"), "260 px canvas"),
    (lambda m: m["layers"]["eyes"].update(default="wide"), "default"),
    (lambda m: m.update(pivot={"x": 2, "y": 0}), "pivot"),
    (lambda m: m.update(regions={"face": {"x": 200, "y": 0, "width": 80, "height": 80}}), "regions.face"),
    (lambda m: m.update(regions={"face": {"x": 0}}), "regions.face"),
    (lambda m: m.update(sequences={"sway": {"fps": 0, "frames": []}}), "fps"),
    (lambda m: m.update(sequences={"sway": {"fps": 8, "frames": [
        {"file": None, "head": {"yaw": 2, "pitch": 0, "roll": 0}}]}}), "head"),
])
def test_validate_manifest_catches(change, msg):
    m = _good_manifest()
    assert alive.validate_manifest(m) == []
    change(m)
    assert any(msg in p for p in alive.validate_manifest(m)), alive.validate_manifest(m)


def test_partial_set_without_the_runtime_states_fails_validation(tmp_path):
    """A `layers.py --states eyes.half,mouth.o` run: valid shapes, but the runtime
    (AliveManifest.validate) would refuse the set, so the validator must too."""
    a = _alive_set()
    del a.states["eyes"]["closed"], a.states["mouth"]["a"]
    m = alive.export(a, tmp_path, {"watch-40": 240})["watch-40"]
    probs = alive.validate_manifest(m, tmp_path / "watch-40")
    assert any("eyes.closed" in p for p in probs) and any("mouth.a" in p for p in probs)


def test_watch_budget_is_spec_200_kb():
    import check_sizes
    assert alive.WATCH_BUDGET_BYTES == check_sizes.BUDGET_BYTES == 200_000
    text = (Path(alive.ART_DIR) / "MANIFEST.md").read_text()
    assert "200000" in text and "204800" not in text
    for name in ("eyes.closed", "mouth.a"):
        assert name in text, name     # the required states are part of the written contract


def test_manifest_md_example_is_valid():
    """art/MANIFEST.md's example is the contract with the runtime: it must validate."""
    text = (Path(alive.ART_DIR) / "MANIFEST.md").read_text()
    block = text.split("```json", 1)[1].split("```", 1)[0]
    assert alive.validate_manifest(json.loads(block)) == []


def test_validate_cli(tmp_path, capsys):
    alive.export(_alive_set(), tmp_path, {"watch-40": 240})
    assert alive.main(["validate", str(tmp_path / "watch-40" / "manifest.json")]) == 0
    (tmp_path / "watch-40" / "eyes_closed.png").unlink()
    assert alive.main(["validate", str(tmp_path / "watch-40" / "manifest.json")]) == 1
    assert "not found" in capsys.readouterr().out


def test_compare_cli(tmp_path, capsys):
    alive.export(_alive_set(), tmp_path / "layers", {"watch-40": 240})
    (tmp_path / "layers" / "timing.json").write_text('{"seconds": 1}')
    assert alive.main(["compare", str(tmp_path / "layers")]) == 0
    rows = json.loads(capsys.readouterr().out)
    assert rows[0]["method"] == "layers" and rows[0]["timing"] == {"seconds": 1}


# ---------------------------------------------------------------- privacy

def test_check_paths_refuses_repo_paths_outside_private_and_out(tmp_path):
    root = alive.REPO_ROOT
    assert alive.check_paths([tmp_path / "a.png"], [alive.OUT_DIR / "alive"]) == []
    assert alive.check_paths([alive.PRIVATE_DIR / "hero.png"]) == []
    assert alive.check_paths([root / "AmikaWatch" / "x.png"])
    assert alive.check_paths(outputs=[root / "art" / "alive_out"])


def _ignored(rel):
    r = subprocess.run(["git", "check-ignore", "-q", "--no-index", rel],
                       cwd=alive.REPO_ROOT, capture_output=True)
    return r.returncode == 0


@pytest.mark.parametrize("rel", [
    "art/out/alive/layers/watch-41/base.png", "art/out/alive/layers/watch-41/manifest.json",
    "art/out/alive/pose/phone/seq_sway_00.png", "art/out/alive/compare.json",
    "art/private/regions.json", "art/private/lbpcascade_animeface.xml", "art/private/tha3/editor.pt",
    "art/out/standin.png", "art/regions.json", "art/standin.png", "art/x.pt",
    "art/private/seethrough/code/README.md", "art/private/seethrough/layerdiff3d/unet/x.safetensors",
    "art/out/alive/seethrough/hero/hero.psd", "art/out/alive/seethrough/hero/face.png",
])
def test_alive_outputs_are_git_ignored(rel):
    assert _ignored(rel), f"{rel} is not git-ignored"


@pytest.mark.parametrize("rel", ["art/alive.py", "art/layers.py", "art/pose.py", "art/standin.py",
                                 "art/test_alive.py", "art/test_layers_pose.py", "art/MANIFEST.md",
                                 "art/seethrough.py", "art/test_seethrough.py",
                                 "art/requirements-seethrough.txt"])
def test_alive_sources_are_not_ignored(rel):
    assert not _ignored(rel), rel


def test_keep_out_round_trips_and_is_never_patched():
    face = Box(100, 100, 200, 200)
    d = alive.regions_from_face(face).to_dict()
    assert "keep_out" not in d
    d["keep_out"] = [{"cx": 160.0, "cy": 186.0, "r": 4.0}]
    r = alive.Regions.from_dict(d)
    assert r.keep_out == [Ellipse(160.0, 186.0, 4.0, 4.0)]
    assert alive.Regions.from_dict(r.to_dict()) == r
    assert r.scaled(0.5).keep_out == [Ellipse(80.0, 93.0, 2.0, 2.0)]
    mask = alive.ellipse_mask((400, 400), r.layer_ellipses("eyes"), 0.35)
    cut = alive.apply_keep_out(mask, [Ellipse(r.eye_left.cx, r.eye_left.cy, 5.0, 5.0)])
    yy, xx = np.mgrid[0:400, 0:400]
    inside = (xx + 0.5 - r.eye_left.cx) ** 2 + (yy + 0.5 - r.eye_left.cy) ** 2 <= 25
    assert (cut[inside] == 0).all() and (cut[~inside] == mask[~inside]).all()
    assert alive.apply_keep_out(mask, []) is mask


def test_hf_pins_cover_what_the_sdxl_tools_load():
    import generate
    rev, pins = alive.HF_PINS[generate.BASE_MODEL]
    assert rev == generate.BASE_REVISION
    for sub in ("unet", "vae", "text_encoder", "text_encoder_2"):
        assert any(f.startswith(sub + "/") and f.endswith(".safetensors") for f in pins), sub
    rev, pins = alive.HF_PINS[generate.IP_ADAPTER_REPO]
    assert rev == generate.IP_ADAPTER_REVISION
    assert f"{generate.IP_ADAPTER_SUBFOLDER}/{generate.IP_ADAPTER_WEIGHT}" in pins
    assert f"{generate.IMAGE_ENCODER_SUBFOLDER}/model.safetensors" in pins
    for _, (rev, pins) in alive.HF_PINS.items():
        assert len(rev) == 40 and not any(f.endswith((".bin", ".pt", ".ckpt", ".pth")) for f in pins)
        assert all(len(h) == 64 and int(h, 16) >= 0 for h in pins.values())


def test_pinned_snapshot_verifies_before_anything_loads(tmp_path, monkeypatch):
    import types
    snap = tmp_path / "snapshots" / "abc"
    (snap / "unet").mkdir(parents=True)
    (snap / "unet" / "w.safetensors").write_bytes(b"weights")
    (snap / "model_index.json").write_text("{}")
    calls = []

    def fake_download(repo, rel, revision):
        calls.append((repo, rel, revision))
        return str(snap / rel)
    monkeypatch.setitem(sys.modules, "huggingface_hub", types.SimpleNamespace(hf_hub_download=fake_download))
    good = {"unet/w.safetensors": alive.sha256_file(snap / "unet" / "w.safetensors"),
            "model_index.json": alive.sha256_file(snap / "model_index.json")}
    pins = {"o/r": ("r" * 40, good)}
    assert alive.pinned_snapshot("o/r", pins=pins) == Path(str(snap) + "/")
    assert {c[2] for c in calls} == {"r" * 40} and len(calls) == 2
    (snap / "unet" / "w.safetensors").write_bytes(b"altered")
    with pytest.raises(ValueError, match="sha256 mismatch: unet/w.safetensors"):
        alive.pinned_snapshot("o/r", pins=pins)
    assert alive.verify_files(snap, {"gone.json": "0" * 64}) == ["missing gone.json"]


def test_export_writes_the_face_box_on_each_canvas(tmp_path):
    a = _alive_set()
    ms = alive.export(a, tmp_path, {"watch-40": 240, "phone": 1024})
    for t, m in ms.items():
        f = Box.from_dict(m["regions"]["face"])
        side = m["canvas"]["width"]
        assert 0 <= f.x and f.x2 <= side and f.w > side / 3, (t, f)
        for e in m["layers"]["eyes"]["states"].values():   # the eyes sit inside the face box
            if e.get("file"):
                eb = Box.from_dict(e)
                assert f.x <= eb.x and eb.x2 <= f.x2 and f.y <= eb.y and eb.y2 <= f.y2, (t, eb, f)
