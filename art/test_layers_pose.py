"""Tests for art/layers.py and art/pose.py with the models replaced by test
doubles that draw on a synthetic cartoon face (test_alive.cartoon). No model is
downloaded or loaded; torch, diffusers and tha3 are never imported.
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
import pytest
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alive  # noqa: E402
import layers  # noqa: E402
import pose  # noqa: E402
from alive import Box, Ellipse  # noqa: E402
from test_alive import SKIN, _paint, cartoon  # noqa: E402


@pytest.fixture
def portrait(tmp_path):
    img, face, regions = cartoon(size=600)
    p = tmp_path / "portrait.png"
    Image.fromarray(img, "RGBA").save(p)
    return p, face, regions


def _face_arg(face):
    return f"{face.x},{face.y},{face.w},{face.h}"


# ---------------------------------------------------------------- layers

class FakeInpainter:
    """Paints the masked area like the state asks: closed eyes = skin with a lash
    line, an open mouth = a dark oval, anything else = a slightly shifted skin."""

    def __init__(self):
        self.calls = []

    def __call__(self, image, mask, prompt, negative, seed, reference, steps, strength, guidance):
        self.calls.append({"prompt": prompt, "seed": seed, "size": image.size, "steps": steps})
        arr = np.array(image.convert("RGB"))
        m = np.array(mask) > 127
        ys, xs = np.nonzero(m)
        out = arr.copy()
        out[m] = SKIN
        if "closed eyes" in prompt:
            for half in (xs < arr.shape[1] / 2, xs >= arr.shape[1] / 2):
                cy = int(ys[half].mean())
                sel = m.copy()
                sel[: cy + 2] = False
                sel[cy + 6:] = False
                out[sel] = (30, 20, 30)
        elif "open mouth" in prompt or ":o" in prompt:
            cy, cx = ys.mean(), xs.mean()
            yy, xx = np.mgrid[0:arr.shape[0], 0:arr.shape[1]]
            oval = ((xx - cx) / (np.ptp(xs) / 8)) ** 2 + ((yy - cy) / (np.ptp(ys) / 8)) ** 2 < 1
            out[oval & m] = (150, 40, 60)
        return Image.fromarray(out)


def test_layers_build_meets_the_judges(portrait, tmp_path):
    path, face, regions = portrait
    fake = FakeInpainter()
    rc = layers.main(["--image", str(path), "--face", _face_arg(face), "--out", str(tmp_path / "out"),
                      "--states", "eyes.closed,eyes.half,mouth.a,blush.on", "--targets", "watch-40,phone",
                      "--work-size", "256"], inpainter_factory=lambda a: fake)
    assert rc == 0
    report = json.loads((tmp_path / "out" / "report.json").read_text())
    for key, info in report["states"].items():
        assert info["changed_outside_mask"] == 0, key
        assert info["seam_ratio"] <= alive.SEAM_MAX_RATIO, (key, info)
    assert all(r <= alive.CLOSED_EYE_MAX_RATIO for r in report["states"]["eyes.closed"]["openness"])
    # fixed seed, the state's tags appended to the portrait prompt, SDXL at the work size
    assert {c["seed"] for c in fake.calls} == {layers.generate.DEFAULT_SEED}
    assert "closed eyes" in fake.calls[0]["prompt"] and fake.calls[0]["size"] == (256, 256)
    for t in ("watch-40", "phone"):
        folder = tmp_path / "out" / t
        m = json.loads((folder / "manifest.json").read_text())
        assert alive.validate_manifest(m, folder) == []
        assert m["method"] == "layers" and set(m["layers"]) == {"eyes", "mouth", "blush"}
        assert m["layers"]["blush"]["default"] is None
    watch = json.loads((tmp_path / "out" / "watch-40" / "manifest.json").read_text())
    assert watch["bytes_total"] < alive.WATCH_BUDGET_BYTES
    assert json.loads((tmp_path / "out" / "timing.json").read_text())["cpu_s_per_state"] >= 0


def test_layers_masks_keep_area_inside_generated_area():
    regions = alive.regions_from_face(Box(100, 100, 200, 200))
    for layer in ("eyes", "mouth", "brows", "blush"):
        gen, keep = layers.masks_for(layer, regions, (400, 400))
        assert (gen[keep > 0] == 1).all(), layer


def test_layers_work_box_holds_the_face():
    r = alive.regions_from_face(Box(100, 120, 200, 200))
    wb = layers.work_box(r, (600, 600))
    assert wb.w == wb.h and wb.x <= 100 and wb.x2 >= 300 and wb.y <= 120 and wb.y2 >= 320


def test_layers_dry_run_loads_nothing(portrait, capsys):
    path, face, _ = portrait
    assert layers.main(["--image", str(path), "--face", _face_arg(face), "--dry-run"]) == 0
    plan = json.loads(capsys.readouterr().out)
    assert plan["states"] == layers.DEFAULT_STATES and plan["prompt_source"] == "placeholder"
    assert "torch" not in sys.modules and "diffusers" not in sys.modules


def test_layers_uses_the_private_prompt(portrait, capsys, monkeypatch, tmp_path):
    path, face, _ = portrait
    monkeypatch.setattr(layers.generate, "PRIVATE_DIR", tmp_path)
    (tmp_path / layers.generate.LOCAL_SETTINGS).write_text(json.dumps({"prompt": "1girl, local"}))
    fake = FakeInpainter()
    assert layers.main(["--image", str(path), "--face", _face_arg(face), "--states", "eyes.closed",
                        "--targets", "watch-40", "--work-size", "256", "--out", str(tmp_path / "o")],
                       inpainter_factory=lambda a: fake) == 0
    assert fake.calls[0]["prompt"] == "1girl, local, " + layers.STATE_TAGS["eyes"]["closed"]


def test_prompt_for_drops_contradicting_tags():
    p = "1girl, gentle smile, looking at viewer, upper body, masterpiece"
    assert layers.prompt_for(p, "eyes", "closed") == ("1girl, gentle smile, upper body, masterpiece, "
                                                      + layers.STATE_TAGS["eyes"]["closed"])
    assert layers.prompt_for(p, "mouth", "a") == "1girl, looking at viewer, upper body, masterpiece, open mouth, :o"
    assert layers.prompt_for(p, "blush", "on").endswith("masterpiece, blush")


@pytest.mark.parametrize("extra, msg", [
    (["--states", "eyes.wink"], "unknown state"),
    (["--targets", "watch-38"], "unknown target"),
    (["--strength", "0"], "--strength"),
    (["--work-size", "100"], "--work-size"),
])
def test_layers_refuses_bad_options(portrait, capsys, extra, msg):
    path, face, _ = portrait
    assert layers.main(["--image", str(path), "--face", _face_arg(face), "--dry-run", *extra]) == 2
    assert msg in capsys.readouterr().err


def test_layers_refuses_outputs_in_the_repo(portrait, capsys):
    path, face, _ = portrait
    bad = alive.REPO_ROOT / "AmikaWatch" / "alive"
    assert layers.main(["--image", str(path), "--face", _face_arg(face), "--out", str(bad), "--dry-run"]) == 2
    assert "inside the repository" in capsys.readouterr().err


def test_layers_needs_a_face(portrait, capsys):
    path, _, _ = portrait
    assert layers.main(["--image", str(path), "--dry-run"]) == 2
    assert "no face" in capsys.readouterr().err


def test_layers_regions_file(portrait, tmp_path, capsys):
    path, face, regions = portrait
    f = tmp_path / "regions.json"
    f.write_text(json.dumps(regions.to_dict()))
    assert layers.main(["--image", str(path), "--regions", str(f), "--dry-run"]) == 0
    assert json.loads(capsys.readouterr().out)["regions"]["face"] == face.to_dict()


def test_every_state_has_tags_and_is_a_manifest_state():
    for layer, states in layers.STATE_TAGS.items():
        for s in states:
            assert s in alive.LAYER_STATES[layer]
    # every non-default state of eyes and mouth is made
    assert {s for s in alive.EYE_STATES if s != "open"} == set(layers.STATE_TAGS["eyes"])
    assert {s for s in alive.MOUTH_STATES if s != "closed"} == set(layers.STATE_TAGS["mouth"])


# ---------------------------------------------------------------- pose

def test_weight_pins_cover_every_variant_and_module():
    assert len(pose.WEIGHT_SHA256) == 20
    for v in pose.VARIANTS:
        for m in pose.MODULES:
            h = pose.WEIGHT_SHA256[f"{v}/{m}.pt"]
            assert len(h) == 64 and int(h, 16) >= 0
    assert all(len(rev) == 40 for rev in pose.THA_MIRRORS.values()) and len(pose.THA_MIRRORS) == 2


def test_verify_weights_flags_missing_and_wrong_files(tmp_path):
    probs = pose.verify_weights(tmp_path, "standard_float")
    assert len(probs) == 5 and all("missing" in p for p in probs)
    (tmp_path / "standard_float").mkdir()
    (tmp_path / "standard_float" / "editor.pt").write_bytes(b"not the weights")
    assert any("sha256" in p for p in pose.verify_weights(tmp_path, "standard_float"))


def test_safe_loader_checks_the_hash_and_loads_tensors_only(tmp_path, monkeypatch):
    f = tmp_path / "standard_float" / "editor.pt"
    f.parent.mkdir()
    f.write_bytes(b"pretend weights")
    calls = []

    class FakeTorch:
        @staticmethod
        def load(path, **kw):
            calls.append(kw)
            return {"w": 1}

    load = pose.safe_loader(FakeTorch, tmp_path, "standard_float")
    with pytest.raises(ValueError, match="not a pinned"):
        load(str(f))
    assert calls == []
    monkeypatch.setitem(pose.WEIGHT_SHA256, "standard_float/editor.pt", alive.sha256_file(f))
    assert load(str(f)) == {"w": 1}
    assert calls == [{"map_location": "cpu", "weights_only": True}]


def test_pose_vector():
    v = pose.pose_vector({"eye_wink": 1.0, "mouth_aaa": 0.5, "iris_small_left": 0.2})
    assert len(v) == 45
    assert v[pose.PARAMETERS.index("eye_wink_left")] == v[pose.PARAMETERS.index("eye_wink_right")] == 1.0
    assert v[pose.PARAMETERS.index("mouth_aaa")] == 0.5
    assert v[pose.PARAMETERS.index("iris_small_right")] == 0.0
    with pytest.raises(KeyError):
        pose.pose_vector({"wink": 1})
    for layer in pose.POSES.values():
        for p in layer.values():
            pose.pose_vector(p)  # every named pose is valid


def test_sequences_are_small_loops():
    sway = pose.sway_poses()
    assert len(sway) == pose.SWAY_FRAMES
    assert all(abs(v) <= 0.2 for p in sway for v in p.values())
    assert sway[0]["head_y"] == 0.0  # the loop starts at rest
    breath = pose.breath_poses()
    assert breath[0]["breathing"] == 0.0 and max(p["breathing"] for p in breath) == pytest.approx(1.0)
    prev = pose.preview_sequences()
    assert len(prev["blink"]) == 5 and len(prev["vowels"]) == 7 and len(prev["emotions"]) == len(alive.EMOTIONS)


def test_tensor_round_trip():
    rng = np.random.default_rng(0)
    img = rng.integers(0, 256, (16, 16, 4), dtype=np.uint8)
    img[0, 0, 3] = 0
    back = pose.Poser.from_tensor_array(pose.Poser.to_tensor_array(img))
    opaque = img[:, :, 3] > 0
    assert np.abs(back.astype(int) - img.astype(int))[opaque].max() <= 1
    assert back[0, 0].tolist() == [0, 0, 0, 0]


class FakePoser:
    """Stands in for THA3 on a framed cartoon: winks paint the eyes shut, vowels
    open the mouth, sway shifts the head, breathing lifts the shoulders by a pixel.
    Like THA3 it also re-renders the whole image (a tiny global change)."""

    def __init__(self, face_in_frame: Box):
        self.regions = alive.regions_from_face(face_in_frame)
        self.calls = 0

    def __call__(self, framed, p):
        self.calls += 1
        out = framed.copy()
        out[:, :, :3] = np.where(out[:, :, 3:4] > 0, np.clip(out[:, :, :3].astype(int) + 1, 0, 255), 0)
        r = self.regions
        if p.get("eye_wink", 0) > 0.5 or p.get("eye_happy_wink", 0) > 0.5:
            for e in (r.eye_left, r.eye_right):
                _paint(out, Ellipse(e.cx, e.cy, e.rx * 0.95, e.ry * 0.95), SKIN)
                _paint(out, Ellipse(e.cx, e.cy + e.ry * 0.3, e.rx * 0.85, e.ry * 0.1), (30, 20, 30))
        if any(k.startswith("mouth_") for k in p):
            m = r.mouth
            _paint(out, Ellipse(m.cx, m.cy, m.rx * 0.6, m.ry * 0.8), (150, 40, 60))
        if any(k.startswith("eyebrow_") for k in p):
            for e in (r.brow_left, r.brow_right):
                _paint(out, Ellipse(e.cx, e.cy, e.rx * 0.7, e.ry * 0.4), (60, 40, 70))
        if p.get("head_y"):
            out = np.roll(out, int(round(p["head_y"] * 20)), axis=1)
        if p.get("breathing"):
            out[300:] = np.roll(out[300:], -int(round(p["breathing"] * 2)), axis=0)
        return out


def test_pose_build_meets_the_judges(portrait, tmp_path):
    path, face, _ = portrait
    holder = {}

    def factory(args):
        fr = alive.tha_framing(face)
        face_t = Box.around(alive.THA_FACE_CENTER[0] - alive.THA_FACE_WIDTH / 2,
                            alive.THA_FACE_CENTER[1] - face.h * fr.scale / 2,
                            alive.THA_FACE_CENTER[0] + alive.THA_FACE_WIDTH / 2,
                            alive.THA_FACE_CENTER[1] + face.h * fr.scale / 2)
        holder["p"] = FakePoser(face_t)
        return holder["p"]

    rc = pose.main(["--image", str(path), "--face", _face_arg(face), "--out", str(tmp_path / "out"),
                    "--targets", "watch-40,phone", "--preview"], poser_factory=factory)
    assert rc == 0
    report = json.loads((tmp_path / "out" / "report.json").read_text())
    for key, info in report["states"].items():
        if info:
            assert info["changed_outside_mask"] == 0, key
    assert all(r <= alive.CLOSED_EYE_MAX_RATIO for r in report["closed_openness"])
    assert report["sway_drift_outside_face_max"] > 0   # the head moved
    assert report["neutral_drift_outside_face"] >= 0
    assert report["frames_rendered"] == holder["p"].calls - 1 - sum(
        len(v) for v in pose.preview_sequences().values())
    for t in ("watch-40", "phone"):
        folder = tmp_path / "out" / t
        m = json.loads((folder / "manifest.json").read_text())
        assert alive.validate_manifest(m, folder) == []
        assert m["method"] == "pose" and pose.CREDIT in m["credits"]
        if t == "phone":
            assert set(m["sequences"]) == {"sway", "breathing"}
            sway = m["sequences"]["sway"]["frames"]
            assert len(sway) == pose.SWAY_FRAMES   # unchanged frames keep their slot
            assert {tuple(f["head"]) for f in sway} == {alive.HEAD_AXES}
            assert max(abs(f["head"]["yaw"]) for f in sway) > 0
        else:  # Watch: breath and sway are runtime transforms; frames would break the budget
            assert "sequences" not in m
        assert "blush" not in m["layers"]  # THA3 cannot blush
        assert m["emotions"]["happy"] == {"eyes": "happy_closed", "mouth": "smile"}
    assert (tmp_path / "out" / "preview" / "preview_blink_02.png").is_file()


def test_pose_refuses_an_opaque_image(tmp_path, capsys):
    p = tmp_path / "opaque.png"
    Image.new("RGBA", (64, 64), (200, 200, 200, 255)).save(p)
    assert pose.main(["--image", str(p), "--face", "10,10,30,30", "--dry-run"]) == 2
    assert "transparent" in capsys.readouterr().err


def test_pose_dry_run_and_missing_weights(portrait, tmp_path, capsys):
    path, face, _ = portrait
    assert pose.main(["--image", str(path), "--face", _face_arg(face), "--dry-run"]) == 0
    plan = json.loads(capsys.readouterr().out)
    assert plan["variant"] == "standard_float" and plan["framing"]["scale"] == pytest.approx(
        alive.THA_FACE_WIDTH / face.w)
    assert pose.main(["--image", str(path), "--face", _face_arg(face), "--weights", str(tmp_path / "w"),
                      "--out", str(tmp_path / "o")]) == 2
    assert "missing" in capsys.readouterr().err
    assert "torch" not in sys.modules and "tha3" not in sys.modules


def test_pose_refuses_paths_in_the_repo(portrait, capsys):
    path, face, _ = portrait
    bad = alive.REPO_ROOT / "docs" / "w"
    assert pose.main(["--image", str(path), "--face", _face_arg(face), "--weights", str(bad), "--dry-run"]) == 2
    assert "inside the repository" in capsys.readouterr().err


def test_readme_credits_tha3_and_names_the_detector():
    text = (alive.ART_DIR / "README.md").read_text()
    assert "CC BY 4.0" in text and "Pramook Khungurn" in text
    assert "lbpcascade_animeface" in text and alive.ANIMEFACE_SHA256 in text
    for repo, rev in pose.THA_MIRRORS.items():
        assert repo in text and rev in text


def test_sway_is_one_period():
    s = pose.sway_poses(8)
    assert s[2]["head_y"] == pytest.approx(0.18 * math.sin(math.pi / 2))


def test_layers_keep_out_leaves_a_mark_untouched(portrait, tmp_path):
    path, face, regions = portrait
    d = regions.to_dict()
    e = regions.mouth
    d["keep_out"] = [{"cx": e.cx + e.rx * 0.4, "cy": e.cy, "r": e.ry * 0.5}]
    rp = tmp_path / "regions.json"
    rp.write_text(json.dumps(d))
    rc = layers.main(["--image", str(path), "--regions", str(rp), "--out", str(tmp_path / "out"),
                      "--states", "mouth.a", "--targets", "phone", "--work-size", "256"],
                     inpainter_factory=lambda a: FakeInpainter())
    assert rc == 0
    base = np.array(Image.open(path).convert("RGBA"))
    r = alive.Regions.from_dict(d)
    edited = alive.composite(base, [layers.build(
        base, r, FakeInpainter(), ["mouth.a"], "p", "n", 1, 1, 0.8, 5.0, 256)[0].states["mouth"]["a"]])
    k = r.keep_out[0]
    yy, xx = np.mgrid[0:base.shape[0], 0:base.shape[1]]
    inside = (xx + 0.5 - k.cx) ** 2 + (yy + 0.5 - k.cy) ** 2 <= k.rx ** 2
    assert (edited[inside] == base[inside]).all()
    assert (edited != base).any()   # the rest of the mouth was repainted


def test_pose_keep_out_maps_into_the_tha_frame(portrait, tmp_path):
    path, face, regions = portrait
    fr = alive.tha_framing(face)
    face_t = Box.around(alive.THA_FACE_CENTER[0] - alive.THA_FACE_WIDTH / 2,
                        alive.THA_FACE_CENTER[1] - face.h * fr.scale / 2,
                        alive.THA_FACE_CENTER[0] + alive.THA_FACE_WIDTH / 2,
                        alive.THA_FACE_CENTER[1] + face.h * fr.scale / 2)
    image = np.array(Image.open(path).convert("RGBA"))
    e = regions.mouth
    mark = Ellipse(e.cx, e.cy, e.ry * 0.5, e.ry * 0.5)
    s, _ = pose.build(image, face, FakePoser(face_t), layers=("mouth",), sequences=False, keep_out=[mark])
    t = mark.scaled(fr.scale, fr.dx, fr.dy)
    a = s.states["mouth"]["a"]
    yy, xx = np.mgrid[0:a.rgba.shape[0], 0:a.rgba.shape[1]]
    inside = (xx + a.x + 0.5 - t.cx) ** 2 + (yy + a.y + 0.5 - t.cy) ** 2 <= t.rx ** 2
    assert inside.any() and (a.rgba[inside][:, 3] == 0).all()


def _face_t(face):
    fr = alive.tha_framing(face)
    return fr, Box.around(alive.THA_FACE_CENTER[0] - alive.THA_FACE_WIDTH / 2,
                          alive.THA_FACE_CENTER[1] - face.h * fr.scale / 2,
                          alive.THA_FACE_CENTER[0] + alive.THA_FACE_WIDTH / 2,
                          alive.THA_FACE_CENTER[1] + face.h * fr.scale / 2)


def test_pose_sway_frames_keep_every_moved_pixel_of_the_changed_box(portrait):
    """Review: at margin 1.05 the box corners got alpha 0 and showed the neutral head."""
    path, face, _ = portrait
    fr, face_t = _face_t(face)
    image = np.array(Image.open(path).convert("RGBA"))
    poser = FakePoser(face_t)
    s, _ = pose.build(image, face, poser, layers=("eyes",), sequences=True)
    framed = alive.apply_framing(image, fr)
    checked = 0
    for p, pz in zip(s.sequences["sway"]["frames"], pose.sway_poses()):
        if p is None:
            continue
        r = poser(framed, pz)
        box = alive.changed_box(s.base, r, 8)
        got = alive.composite(s.base, [p])[box.y:box.y2, box.x:box.x2].astype(int)
        want = r[box.y:box.y2, box.x:box.x2].astype(int)
        opaque = want[:, :, 3] == 255   # a patch draws over the base; it cannot erase it
        assert np.abs(got - want)[opaque].max() <= 1
        checked += 1
    assert checked


def test_pose_refuses_a_regions_file_in_the_repository(portrait, capsys):
    """regions.json holds the private portrait's keep-out marks: like layers.py,
    only art/private or outside the repository."""
    path, face, _ = portrait
    rp = alive.REPO_ROOT / "docs" / "regions.json"
    assert pose.main(["--image", str(path), "--regions", str(rp), "--dry-run"]) == 2
    assert "regions.json" in capsys.readouterr().err


class CountedClock:
    """pose.py's clock, moved only by the work the test counts: machine load cannot change it (F-build-70: the real
    CPU clock read 0.054 against 0.068 s in a full gate, over the bar, with nothing wrong)."""

    def __init__(self):
        self.now = 0.0

    def process_time(self):
        return self.now

    monotonic = process_time


def test_pose_timing_leaves_out_the_preview_renders(portrait, tmp_path, monkeypatch):
    path, face, _ = portrait
    _, face_t = _face_t(face)
    clock = CountedClock()
    save = alive.save_png

    class CountedPoser(FakePoser):
        def __call__(self, framed, p):
            clock.now += 1.0  # a render
            return super().__call__(framed, p)

    def counted_save(*args, **kwargs):
        clock.now += 5.0  # a saved picture
        return save(*args, **kwargs)

    monkeypatch.setattr(pose, "time", clock)
    monkeypatch.setattr(alive, "save_png", counted_save)
    per = {}
    for preview in (False, True):
        out = tmp_path / str(preview)
        rc = pose.main(["--image", str(path), "--face", _face_arg(face), "--out", str(out),
                        "--targets", "watch-40"] + (["--preview"] if preview else []),
                       poser_factory=lambda args: CountedPoser(face_t))
        assert rc == 0
        per[preview] = json.loads((out / "report.json").read_text())["cpu_s_per_frame"]
    assert list((tmp_path / "True" / "preview").glob("preview_*.png")), "the preview renders were made"
    # One render a frame, exactly: neither the preview's own renders nor its saved pictures are counted.
    assert per == {False: 1.0, True: 1.0}
