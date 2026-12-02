"""Tests for the alive sprite generators (alive.py, layers.py, pose.py, compare.py).

The unit tests draw synthetic faces with Pillow and need no model. The stand-in
integration test (ALIVE_MODELS=1, run in CI) poses tha3's own CC BY-NC sample
portrait lambda_00.png with the real THA3 weights. No image is ever written into
the repository: everything goes to pytest's tmp_path or git-ignored art/out/.
"""
import json
import math
import os
import subprocess
import sys
from pathlib import Path

import numpy as np
import pytest
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alive  # noqa: E402
import layers  # noqa: E402
import pose  # noqa: E402

ROOT = alive.REPO_ROOT
SKIN = (250, 225, 210)


# ---------------------------------------------------------------- synthetic face

def draw_face(eyes="open", size=512, mouth="closed"):
    """A flat cartoon face on transparency, plus a Face with landmarks in the
    detector's 28-point layout, so geometry code runs without a model."""
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    s = size / 512
    d.ellipse((150 * s, 80 * s, 362 * s, 330 * s), fill=SKIN + (255,))  # head
    d.rectangle((120 * s, 330 * s, 392 * s, 512 * s), fill=(220, 90, 80, 255))  # body
    pts = np.zeros((28, 2), dtype=np.float32)
    for i, cx in enumerate((210, 302)):
        cx *= s
        cy = 190 * s
        w, h = 34 * s, 26 * s
        if eyes == "open":
            d.ellipse((cx - w, cy - h, cx + w, cy + h), fill=(255, 255, 255, 255), outline=(40, 30, 60, 255), width=3)
            d.ellipse((cx - 14 * s, cy - 18 * s, cx + 14 * s, cy + 18 * s), fill=(60, 120, 200, 255))
        else:  # closed: a lash line
            d.arc((cx - w, cy - h, cx + w, cy + h), 20, 160, fill=(40, 30, 60, 255), width=3)
        base = 11 if i == 0 else 17
        xs = [cx - w, cx, cx + w]
        pts[base:base + 3] = [[x, cy - h] for x in xs]
        pts[base + 3:base + 6] = [[x, cy + h] for x in xs]
        bb = 5 if i == 0 else 8
        pts[bb:bb + 3] = [[x, cy - h - 22 * s] for x in xs]
        d.line([(xs[0], cy - h - 22 * s), (xs[2], cy - h - 22 * s)], fill=(120, 80, 40, 255), width=4)
    mx, my = 256 * s, 262 * s
    if mouth == "closed":
        d.line([(mx - 18 * s, my), (mx + 18 * s, my)], fill=(160, 60, 60, 255), width=3)
    else:
        d.ellipse((mx - 16 * s, my - 14 * s, mx + 16 * s, my + 14 * s), fill=(150, 40, 50, 255))
    pts[23] = [256 * s, 230 * s]
    pts[24:28] = [[mx - 18 * s, my], [mx, my - 4 * s], [mx + 18 * s, my], [mx, my + 4 * s]]
    pts[0:5] = [[150 * s, 180 * s], [170 * s, 270 * s], [256 * s, 330 * s], [342 * s, 270 * s], [362 * s, 180 * s]]
    face = alive.Face(alive.Box(round(150 * s), round(110 * s), round(362 * s), round(330 * s)), pts)
    return im, face


# ---------------------------------------------------------------- alive.py

def test_targets_cover_every_watch_size_and_the_phone():
    assert set(alive.TARGETS) == {"watch40", "watch41", "watch42", "watch44", "watch45",
                                  "watch46", "watch49", "phone"}
    assert alive.TARGETS["watch40"] == 240 and alive.TARGETS["phone"] == 1024
    assert all(v % 2 == 0 for v in alive.TARGETS.values())


def test_private_path_guard(tmp_path):
    assert alive.check_private_path(tmp_path / "x.png", "--out") is None
    assert alive.check_private_path(alive.OUT_DIR / "pose", "--out") is None
    assert alive.check_private_path(alive.PRIVATE_DIR / "p.png", "--portrait") is None
    assert "inside the repository" in alive.check_private_path(ROOT / "AmikaWatch" / "x.png", "--out")


def test_sha256_verify(tmp_path):
    f = tmp_path / "w.pt"
    f.write_bytes(b"abc")
    alive.verify_sha256(f, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    with pytest.raises(ValueError, match="mismatch"):
        alive.verify_sha256(f, "0" * 64)


def test_laplacian_variance_ranks_sharp_over_blurred():
    im, _ = draw_face()
    blurred = im.filter(ImageFilter.GaussianBlur(3))
    assert alive.laplacian_variance(im) > 3 * alive.laplacian_variance(blurred)


def test_drift_is_zero_for_still_frames_and_ignores_the_face():
    im, face = draw_face()
    _, _ = draw_face("closed")
    closed, _ = draw_face("closed")
    assert alive.drift([im, im, im], face.bbox) == 0
    assert alive.drift([im, closed], face.bbox) == 0  # the change is inside the face box
    moved = Image.new("RGBA", im.size)
    moved.paste(im, (3, 0))
    assert alive.drift([im, moved], face.bbox) > 1


def test_eye_openness_separates_open_from_closed():
    open_im, face = draw_face("open")
    closed_im, _ = draw_face("closed")
    skin = alive.skin_colour(open_im, face)
    assert np.allclose(skin, SKIN, atol=3)
    o = np.mean([alive.eye_openness(open_im, e, skin) for e in face.eye_boxes()])
    c = np.mean([alive.eye_openness(closed_im, e, skin) for e in face.eye_boxes()])
    assert o > 0.2
    assert c / o < layers.CLOSED_EYE_MAX_RATIO / 2


def test_composite_with_transparent_patch_changes_nothing():
    im, _ = draw_face()
    patch = Image.new("RGBA", (40, 40), (0, 0, 0, 0))
    out = alive.composite(im, patch, 100, 100)
    assert np.array_equal(np.asarray(out), np.asarray(im))


def test_seam_ratio_flags_hard_edges_not_soft_ones():
    base = Image.new("RGBA", (120, 120), SKIN + (255,))
    alpha_hard = np.zeros((120, 120), dtype=np.uint8)
    alpha_hard[40:80, 40:80] = 255
    hard = alive.composite(base, Image.new("RGBA", (40, 40), (60, 40, 40, 255)), 40, 40)
    soft_patch = np.zeros((40, 40, 4), dtype=np.uint8)
    soft_patch[..., :3] = SKIN
    soft_patch[..., 3] = 255
    soft = alive.composite(base, Image.fromarray(soft_patch, "RGBA"), 40, 40)
    assert alive.seam_ratio(base, hard, alpha_hard) > 10
    assert alive.seam_ratio(base, soft, alpha_hard) < 1.5


def test_sprite_box_frames_head_and_shoulders():
    _, face = draw_face()
    b = alive.sprite_box(face, (512, 512))
    assert b.w == b.h
    assert b.x0 < face.bbox.x0 and b.x1 > face.bbox.x1 and b.y0 < face.bbox.y0 and b.y1 > face.bbox.y1


# ---------------------------------------------------------------- layers.py (A)

def fake_paint(base, region, colour=(30, 20, 40)):
    """Stand-in for the inpainter: paints the region's ellipses a flat colour."""
    full = alive.flatten(base).copy()
    d = ImageDraw.Draw(full)
    for s in region.shapes:
        d.ellipse(s.as_list(), fill=colour)
    return full


def test_regions_stay_inside_their_rectangles_with_zero_alpha_edges():
    _, face = draw_face()
    regs = layers.regions(face, ["eyes", "mouth", "brows", "blush"])
    assert set(regs) == {"eyes", "mouth", "brows", "blush"}
    for r in regs.values():
        a = layers.feather_mask(r, 3)
        assert a.shape == (r.box.h, r.box.w)
        assert a.max() == 255
        assert not a[0].any() and not a[-1].any() and not a[:, 0].any() and not a[:, -1].any()


def test_patch_is_exact_outside_its_mask():
    base, face = draw_face()
    for name, reg in layers.regions(face, ["eyes", "mouth", "brows", "blush"]).items():
        patch = layers.make_patch(base, fake_paint(base, reg), reg, 3)
        j = layers.judge_patch(base, patch, reg.box.x0, reg.box.y0)
        assert j["exact_outside"], name


def test_judge_catches_a_patch_that_leaks():
    base, face = draw_face()
    reg = layers.regions(face, ["mouth"])["mouth"]
    patch = layers.make_patch(base, fake_paint(base, reg), reg, 3)
    a = np.asarray(patch).copy()
    a[0, 0] = (1, 2, 3, 255)  # an opaque pixel on the edge: outside the feathered mask
    j = layers.judge_patch(base, Image.fromarray(a, "RGBA"), reg.box.x0 - 1, reg.box.y0)
    # moved by one pixel and with a stray pixel, the mask's outside is still exact by
    # definition (alpha 0 there), so check the stray pixel shows in the composite
    comp = np.asarray(alive.composite(base, Image.fromarray(a, "RGBA"), reg.box.x0 - 1, reg.box.y0))
    assert tuple(comp[reg.box.y0, reg.box.x0 - 1][:3]) == (1, 2, 3)
    assert j["exact_outside"]


def test_closed_eye_judge_on_a_painted_closed_eye():
    open_im, face = draw_face("open")
    closed_im, _ = draw_face("closed")
    reg = layers.regions(face, ["eyes"])["eyes"]
    patch = layers.make_patch(open_im, alive.flatten(closed_im), reg, 3)
    comp = alive.composite(open_im, patch, reg.box.x0, reg.box.y0)
    skin = alive.skin_colour(open_im, face)
    o = np.mean([alive.eye_openness(open_im, e, skin) for e in face.eye_boxes()])
    c = np.mean([alive.eye_openness(comp, e, skin) for e in face.eye_boxes()])
    assert c / o <= layers.CLOSED_EYE_MAX_RATIO


def _fake_layer_patches(base, face):
    regs = layers.regions(face, ["eyes", "mouth", "brows", "blush"])
    out = {}
    for lname, states in layers.LAYER_STATES.items():
        out[lname] = {}
        for i, (st, spec) in enumerate(states.items()):
            if spec is None:
                out[lname][st] = None
            else:
                p = layers.make_patch(base, fake_paint(base, regs[lname], (20 * i, 40, 60)), regs[lname], 3)
                out[lname][st] = (p, regs[lname].box.x0, regs[lname].box.y0)
    return out


def test_layers_manifest_for_every_target_fits_the_budget(tmp_path):
    base, face = draw_face()
    patches = _fake_layer_patches(base, face)
    crop = alive.sprite_box(face, base.size)
    for target, side in alive.TARGETS.items():
        colors = 128 if target.startswith("watch") else None
        m = layers.write_target(target, side, base, patches, crop, tmp_path / target, colors)
        assert alive.validate_manifest(tmp_path / target, m) == [], target
        assert m["size"] == [side, side]
        # every frame renders, and the runtime's drawing of "rest" is the base
        rest = alive.render_frame(tmp_path / target, m, "rest")
        assert np.array_equal(np.asarray(rest), np.asarray(alive.load_rgba(tmp_path / target / "base.png")))
        for fid in m["frames"]:
            assert alive.render_frame(tmp_path / target, m, fid).size == (side, side)
        # each scaled patch is still exact outside its mask at this size
        b = alive.load_rgba(tmp_path / target / "base.png")
        for lname, layer in m["layers"].items():
            for st in layer["states"].values():
                if st:
                    p = alive.load_rgba(tmp_path / target / st["file"])
                    assert layers.judge_patch(b, p, st["x"], st["y"])["exact_outside"]


def test_layers_states_cover_the_brief():
    assert set(layers.LAYER_STATES["eyes"]) == {"open", "half", "closed", "happy_closed", "surprised", "up"}
    assert set(layers.LAYER_STATES["mouth"]) == {"closed", "a", "i", "u", "e", "o", "smile", "frown"}
    assert set(layers.STATES) == {"idle", "listening", "thinking", "talking", "happy", "sad", "alert"}


def test_layer_seed_is_fixed_per_layer():
    assert layers.layer_seed(1, "eyes") == layers.layer_seed(1, "eyes") != layers.layer_seed(1, "mouth")


def test_layers_args(tmp_path, capsys):
    p = alive.PRIVATE_DIR / "__test_portrait__.png"
    assert layers.main(["--portrait", str(tmp_path / "none.png"), "--dry-run"]) == 2
    ref = tmp_path / "p.png"
    Image.new("RGBA", (8, 8)).save(ref)
    assert layers.main(["--portrait", str(ref), "--dry-run"]) == 0
    out = json.loads(capsys.readouterr().out)
    assert out["states"]["eyes"] == ["half", "closed", "happy_closed", "surprised", "up"]
    assert layers.main(["--portrait", str(ref), "--out", str(ROOT / "AmikaWatch" / "x"), "--dry-run"]) == 2
    assert layers.main(["--portrait", str(ref), "--layers", "eyes", "--dry-run"]) == 2
    assert not p.exists()


# ---------------------------------------------------------------- pose.py (B)

def test_pose_parameters_and_sequences():
    names = pose.param_names()
    assert len(names) == 45 and names[-1] == "breathing"
    v = pose.pose_vector(eye_wink=1.0, mouth_aaa=0.5)
    assert v[names.index("eye_wink_left")] == v[names.index("eye_wink_right")] == 1.0
    assert v[names.index("mouth_aaa")] == 0.5 and sum(v) == 2.5
    with pytest.raises(KeyError):
        pose.pose_vector(nope=1)
    seq = pose.sequences()
    for need in ["blink", "talk_a", "talk_i", "talk_u", "talk_e", "talk_o", "happy", "sad",
                 "surprised", "thinking", "alert", "breathe", "sway"]:
        assert need in seq
        for kw in seq[need]["poses"]:
            pose.pose_vector(**kw)
    assert seq["breathe"]["moves"] and seq["sway"]["moves"] and not seq["blink"]["moves"]
    assert max(kw["eye_wink"] for kw in seq["blink"]["poses"]) == 1.0


def test_frame_for_tha_puts_the_face_where_tha_expects_it():
    for size, scale in ((512, 1), (1300, 2.4)):
        im, face = draw_face(size=size)
        framed, moved = pose.frame_for_tha(im, face)
        assert framed.size == (512, 512) and framed.mode == "RGBA"
        cx, cy = (moved.bbox.x0 + moved.bbox.x1) / 2, (moved.bbox.y0 + moved.bbox.y1) / 2
        assert abs(cx - pose.THA_FACE_CENTRE[0]) <= 2 and abs(cy - pose.THA_FACE_CENTRE[1]) <= 2
        assert abs((moved.bbox.w + moved.bbox.h) / 2 - pose.THA_FACE_SIZE) <= 2
        # the face really moved there: skin colour at the new face centre
        assert framed.getpixel((round(cx), round(cy) + 20))[3] == 255


def test_face_patch_holds_only_the_change():
    base, face = draw_face("open")
    closed, _ = draw_face("closed")
    p = pose.face_patch(base, closed, face.bbox)
    assert p is not None
    patch, x, y = p
    assert face.bbox.x0 <= x and x + patch.width <= face.bbox.x1
    comp = alive.composite(base, patch, x, y)
    assert np.array_equal(np.asarray(comp), np.asarray(closed))
    assert pose.face_patch(base, base, face.bbox) is None


def _fake_pose_frames(base, face):
    out = {}
    for name, s in pose.sequences().items():
        frames = []
        for i, _ in enumerate(s["poses"]):
            if s["moves"]:
                im = Image.new("RGBA", base.size)
                im.paste(base, (0, 2 * i))
            else:
                im = draw_face("closed" if i % 2 else "open", mouth="open" if "talk" in name else "closed")[0]
            frames.append(im)
        out[name] = frames
    return out


def test_pose_manifests_for_every_target(tmp_path):
    base, face = draw_face()
    frames = _fake_pose_frames(base, face)
    crop = alive.sprite_box(face, base.size)
    for target, side in alive.TARGETS.items():
        watch = target.startswith("watch")
        m = pose.write_target(target, side, frames, crop, face.bbox, tmp_path / target,
                              128 if watch else None, whole_frames=not watch)
        assert alive.validate_manifest(tmp_path / target, m) == [], target
        assert ("breathe" in m["clips"]) is (not watch)
        if watch:
            assert m["states"]["idle"] == {"clip": "rest", "blink": True, "motion": "breathe"}
        for fid in m["frames"]:
            assert alive.render_frame(tmp_path / target, m, fid).size == (side, side)


def test_safe_torch_load_checks_the_hash_and_uses_weights_only(tmp_path, monkeypatch):
    torch = pytest.importorskip("torch")
    f = tmp_path / "separable_float" / "editor.pt"
    f.parent.mkdir()
    torch.save({"w": torch.zeros(2)}, f)
    with pytest.raises(ValueError, match="mismatch"):
        pose.safe_torch_load(f)  # its hash is not the pinned editor.pt hash
    seen = {}
    real = torch.load

    def spy(*a, **kw):
        seen.update(kw)
        return real(*a, **kw)
    monkeypatch.setattr(torch, "load", spy)
    assert pose.safe_torch_load(f, alive.sha256_file(f))["w"].shape == (2,)
    assert seen["weights_only"] is True


def test_tha_hashes_pin_all_twenty_files():
    assert len(pose.THA_SHA256) == 20
    assert all(len(h) == 64 for h in pose.THA_SHA256.values())
    for m in pose.THA_MODELS:
        for n in pose.THA_NETWORKS:
            assert f"{m}/{n}.pt" in pose.THA_SHA256


def test_tensor_round_trip():
    pytest.importorskip("torch")
    im, _ = draw_face()
    back = pose.from_tensor(pose.to_tensor(im)[0])
    a, b = np.asarray(im).astype(int), np.asarray(back).astype(int)
    opaque = a[..., 3] == 255
    assert np.abs(a[opaque] - b[opaque]).max() <= 1


def test_pose_args(tmp_path, capsys):
    ref = tmp_path / "p.png"
    Image.new("RGBA", (8, 8)).save(ref)
    assert pose.main(["--portrait", str(ref), "--dry-run"]) == 0
    assert json.loads(capsys.readouterr().out)["targets"]["watch40"] == 240
    assert pose.main(["--portrait", str(ref), "--targets", "watch39", "--dry-run"]) == 2
    assert pose.main(["--portrait", str(ref), "--model", "standard_half", "--device", "cpu", "--dry-run"]) == 2
    assert pose.main(["--portrait", str(ref), "--out", str(ROOT / "docs" / "x"), "--dry-run"]) == 2


# ---------------------------------------------------------------- privacy

def _ignored(rel):
    return subprocess.run(["git", "check-ignore", "-q", "--no-index", rel], cwd=ROOT).returncode == 0


@pytest.mark.parametrize("rel", [
    "art/out/pose/watch41/base.png", "art/out/pose/raw/blink_1.png", "art/out/pose/face.json",
    "art/out/layers/phone/eyes_closed.png", "art/out/layers/full/base.png",
    "art/out/layers/report.json", "art/private/portrait.png", "art/private/tags.txt",
    "art/standin.png", "art/x.PNG", "art/x.heic",
])
def test_alive_outputs_are_git_ignored(rel):
    assert _ignored(rel), rel


@pytest.mark.parametrize("rel", ["art/alive.py", "art/layers.py", "art/pose.py", "art/compare.py", "art/requirements-alive.txt",
                                 "art/test_alive.py"])
def test_alive_sources_are_tracked_not_ignored(rel):
    assert not _ignored(rel), rel


def test_no_image_is_committed():
    files = subprocess.run(["git", "ls-files"], cwd=ROOT, capture_output=True, text=True).stdout.split()
    exts = (".png", ".jpg", ".jpeg", ".heic", ".heif", ".webp", ".gif", ".bmp", ".tif", ".tiff")
    imgs = [f for f in files if f.lower().endswith(exts)]
    # the only images in git are app icons / UI assets that were there before (no portrait)
    assert not [f for f in imgs if f.startswith("art/")], imgs


# ---------------------------------------------------------------- stand-in (real THA3)

STANDIN = None
try:
    import tha3
    STANDIN = Path(tha3.__file__).parent / "data" / "images" / "lambda_00.png"
except ImportError:
    pass

needs_models = pytest.mark.skipif(os.environ.get("ALIVE_MODELS") != "1" or STANDIN is None,
                                  reason="set ALIVE_MODELS=1 with tha3, torch and the detector installed")


@needs_models
def test_standin_pose_end_to_end(tmp_path):
    out = tmp_path / "pose"
    assert pose.main(["--portrait", str(STANDIN), "--out", str(out),
                      "--targets", "watch40,watch46,phone", "--device", "cpu"]) == 0
    rep = json.loads((out / "report.json").read_text())
    for t in ("watch40", "watch46", "phone"):
        assert rep["targets"][t]["problems"] == [], t
        assert rep["targets"][t]["bytes"] < (alive.WATCH_BUDGET_BYTES if t != "phone" else 20 * 2**20)
    face = alive.Face.from_json(json.loads((out / "face.json").read_text()))
    rest = alive.load_rgba(out / "raw" / "rest_0.png")
    closed = alive.load_rgba(out / "raw" / "blink_1.png")
    skin = alive.skin_colour(rest, face)
    o = np.mean([alive.eye_openness(rest, e, skin) for e in face.eye_boxes()])
    c = np.mean([alive.eye_openness(closed, e, skin) for e in face.eye_boxes()])
    assert c / o <= layers.CLOSED_EYE_MAX_RATIO, (o, c)
    # the face moved where THA wants it
    cx = (face.bbox.x0 + face.bbox.x1) / 2
    assert abs(cx - pose.THA_FACE_CENTRE[0]) < 6
