"""`amika-studio motion` (studio/motion.py) on a drawn stand-in (shapes, not a person) with the fake backend.
ffmpeg encodes when it is installed (CI sets STUDIO_REQUIRE_FFMPEG=1); otherwise a raw stand-in encoder."""
from __future__ import annotations

import io
import json
import os
import shutil
import subprocess
from pathlib import Path

import numpy as np
import pytest
from PIL import Image, ImageDraw

from studio import cli, motion
from studio.common import Out, StudioError

GIB = 1024 ** 3
FFMPEG = shutil.which("ffmpeg") is not None
if os.environ.get("STUDIO_REQUIRE_FFMPEG") and not FFMPEG:
    raise RuntimeError("STUDIO_REQUIRE_FFMPEG is set but ffmpeg is missing")
ENCODER = None if FFMPEG else motion.raw_encoder
SIZE = 128


def standin(size=SIZE) -> Image.Image:
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([size * .3, size * .12, size * .7, size * .52], fill=(250, 220, 200, 255))
    for x in (.38, .54):
        d.ellipse([size * x, size * .25, size * (x + .08), size * .32], fill=(60, 40, 120, 255))
    d.arc([size * .44, size * .36, size * .56, size * .44], 20, 160, fill=(180, 60, 80, 255), width=2)
    d.rectangle([size * .35, size * .52, size * .65, size * .95], fill=(80, 120, 200, 255))
    return im


def alive_dir(tmp_path: Path) -> Path:
    """An amika-alive/1 phone target as the art tooling writes it (art/MANIFEST.md), drawn shapes only."""
    folder = tmp_path / "alive" / "phone"
    folder.mkdir(parents=True)
    standin(1024).save(folder / "base.png")
    (folder / "manifest.json").write_text(json.dumps({
        "schema": "amika-alive/1", "target": "phone", "method": "layers", "canvas": {"width": 1024, "height": 1024},
        "base": "base.png", "regions": {"face": {"x": 307, "y": 123, "width": 410, "height": 410}},
        "layers": {"mouth": {"default": "closed", "states": {"closed": {"file": None}}}}}))
    return tmp_path / "alive"


def run(tmp_path, clips=("idle_breath", "laugh"), targets=("watch-41", "phone"), backend=None, **kw):
    look = motion.load_look(alive_dir=alive_dir(tmp_path) if not (tmp_path / "alive").exists() else tmp_path / "alive",
                            size=SIZE)
    s = io.StringIO()
    res = motion.run(tmp_path / "out", Out(s), look, backend=backend or motion.FakeBackend(64), clips=clips,
                     targets=targets, encoder=ENCODER, **kw)
    return res, s.getvalue()


def test_alive_input_gives_the_rest_pose_and_face_box(tmp_path):
    look = motion.load_look(alive_dir=alive_dir(tmp_path))
    assert look.rest_rgba.shape == (1024, 1024, 4) and look.face == (307, 123, 410, 410) and look.mouth_layer
    small = motion.load_look(alive_dir=tmp_path / "alive", size=256)
    assert small.face == (77, 31, 102, 102)


def test_look_input_needs_a_face_box_or_says_it_guessed(tmp_path):
    standin(300).save(tmp_path / "look.png")
    look = motion.load_look(look=tmp_path / "look.png", size=SIZE)
    assert look.source == "look+default-face-box" and not look.mouth_layer
    with pytest.raises(StudioError, match="not inside"):
        motion.load_look(look=tmp_path / "look.png", face_box=[100, 100, 200, 200], size=SIZE)
    with pytest.raises(StudioError):
        motion.load_look()


def test_close_loop_starts_and_ends_on_rest_exactly():
    rng = np.random.default_rng(1)
    rest = rng.integers(0, 255, (32, 32, 3), dtype=np.uint8)
    frames = np.stack([np.clip(rest.astype(int) + i * 3, 0, 255).astype(np.uint8) for i in range(25)])
    c = motion.close_loop(frames, rest)
    assert (c.frames[0] == rest).all() and (c.frames[-1] == rest).all()
    assert c.end_diff_before > 0.1 and c.rest_seam < c.end_diff_before


def test_close_loop_cuts_where_the_clip_comes_back_to_rest():
    rest = np.zeros((16, 16, 3), np.uint8)
    away = [min(i, 40 - i) * 4 for i in range(41)]  # out and back: nearest rest again at the end
    frames = np.stack([np.full((16, 16, 3), v, np.uint8) for v in away[:38]] + [np.full((16, 16, 3), 60, np.uint8)] * 3)
    c = motion.close_loop(frames, rest)
    assert c.cut == 37


def test_face_tracking_follows_a_moving_face():
    rest = np.asarray(standin(SIZE).convert("RGB"))
    frames = np.stack([rest] + [np.roll(np.roll(rest, d, axis=1), d // 2, axis=0) for d in (2, 4, 6)])
    face = (int(SIZE * .3), int(SIZE * .12), int(SIZE * .4), int(SIZE * .4))
    offs = motion.track_face(frames, face)
    assert offs == [(0, 0), (2, 1), (4, 2), (6, 3)]
    scores = motion.face_scores(frames, face, offs)
    assert min(scores) > 0.95
    untracked = motion.face_scores(frames, face, [(0, 0)] * 4)
    assert untracked[-1] < scores[-1]


def test_ssim_is_one_for_the_same_image_and_lower_for_another():
    rng = np.random.default_rng(2)
    a = rng.integers(0, 255, (40, 40)).astype(float)
    assert motion.ssim(a, a) == pytest.approx(1.0)
    assert motion.ssim(a, rng.integers(0, 255, (40, 40)).astype(float)) < 0.2


def test_key_alpha_and_packing():
    rgb = np.array([[motion.KEY, (250, 220, 200)]], np.uint8)
    a = motion.key_alpha(rgb)
    assert a[0, 0] == 0 and a[0, 1] == 255
    packed = motion.pack_alpha(rgb, a)
    assert packed.shape == (1, 4, 3) and (packed[0, 2] == 0).all() and (packed[0, 3] == 255).all()


def test_resample_keeps_the_last_rest_frame():
    seq = list(range(97))
    got = motion.resample(seq, 24, 15)
    assert got[0] == 0 and got[-1] == 96 and len(got) == 61


def test_run_writes_manifests_every_reader_can_trust(tmp_path):
    res, text = run(tmp_path)
    assert set(res.manifests) == {"watch-41", "phone"}
    w = json.loads(res.manifests["watch-41"].read_text())
    p = json.loads(res.manifests["phone"].read_text())
    for m in (w, p):
        assert motion.validate_manifest(m) == [] and m["schema"] == "amika-motion/1"
        assert [c["id"] for c in m["clips"]] == ["idle_breath", "laugh"]
    assert w["canvas"] == {"width": 260, "height": 260} and w["fps"] == 15 and w["background"] == "#000000"
    assert w["budget_bytes"] == motion.WATCH_BUDGET
    assert w["within_budget"] is (w["bytes_total"] <= w["budget_bytes"])  # the raw stand-in encoder (no ffmpeg) is big
    assert p["budget_bytes"] is None and p["clips"][0]["alpha"] == "packed_right" and w["clips"][0]["alpha"] == "none"
    idle, laugh = {c["id"]: c for c in w["clips"]}["idle_breath"], {c["id"]: c for c in w["clips"]}["laugh"]
    assert idle["mouth_overlay"] is True and laugh["mouth_overlay"] is False and laugh["cue"] == "laugh"
    assert idle["states"] == ["idle"] and idle["kind"] == "loop"
    assert 0 < idle["face_similarity"]["min"] <= idle["face_similarity"]["mean"] <= 1
    assert (tmp_path / "out" / "motion" / "watch-41" / "rest.png").is_file()
    rep = json.loads((tmp_path / "out" / "motion" / "motion_report.json").read_text())
    assert rep["backend"] == "fake" and len(rep["clips"]) == 2 and "not measured" in rep["note"]
    if FFMPEG:
        assert idle["codec"] == "hevc" and p["clips"][0]["codec"] == "h264"


@pytest.mark.skipif(not FFMPEG, reason="needs ffmpeg/ffprobe")
def test_encoded_files_have_the_promised_size_codec_and_frames(tmp_path):
    res, _ = run(tmp_path, clips=("nod_yes",))
    for target, m in ((t, json.loads(p.read_text())) for t, p in res.manifests.items()):
        c = m["clips"][0]
        f = res.manifests[target].parent / c["file"]
        probe = json.loads(subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-count_frames",
                                           "-show_entries", "stream=codec_name,codec_tag_string,width,height,nb_read_frames",
                                           "-of", "json", str(f)], capture_output=True, text=True, check=True).stdout)
        s = probe["streams"][0]
        size = motion.TARGETS[target]
        assert (s["width"], s["height"]) == ((size, size) if target != "phone" else (2 * size, size))
        assert s["codec_name"] == c["codec"] and int(s["nb_read_frames"]) == c["frame_count"]
        if target != "phone":
            assert s["codec_tag_string"] == "hvc1"


def test_rerun_resumes_generated_clips_and_new_seed_redoes_them(tmp_path):
    calls = []

    class Counting(motion.FakeBackend):
        def generate(self, *a, **k):
            calls.append(1)
            return super().generate(*a, **k)

    run(tmp_path, clips=("nod_yes",), targets=("watch-41",), backend=Counting(64))
    _, text = run(tmp_path, clips=("nod_yes",), targets=("watch-41",), backend=Counting(64))
    assert len(calls) == 1 and "resumed" in text
    run(tmp_path, clips=("nod_yes",), targets=("watch-41",), backend=Counting(64), seed=99)
    assert len(calls) == 2


def test_over_budget_watch_target_is_encoded_smaller_and_reported(tmp_path):
    sizes = []

    def enc(frames, path, fps, kind, crf=None):
        sizes.append(crf)
        n = 5000 if crf is None else 2000 if crf == 34 else 100
        path.write_bytes(b"x" * n)
        return "hevc"

    look = motion.load_look(alive_dir=alive_dir(tmp_path), size=SIZE)
    res = motion.run(tmp_path / "out", Out(io.StringIO()), look, backend=motion.FakeBackend(64), clips=("nod_yes",),
                     targets=("watch-41",), encoder=enc, watch_budget=1000)
    m = json.loads(res.manifests["watch-41"].read_text())
    assert sizes == [None, 34, 38] and m["bytes_total"] == 100 and m["within_budget"] is True


def test_unknown_clip_or_target_is_refused(tmp_path):
    with pytest.raises(StudioError, match="Unknown clip"):
        run(tmp_path, clips=("moonwalk",))
    with pytest.raises(StudioError, match="Unknown target"):
        run(tmp_path, targets=("watch-99",))


def test_frames_follow_wans_4k_plus_1_rule():
    assert motion.frames_for(4.0) == 97 and motion.frames_for(2.0) == 49 and (motion.frames_for(2.5) - 1) % 4 == 0


def test_every_clip_the_brief_asks_for_is_in_the_catalog():
    assert set(motion.CLIP_IDS) == {"idle_breath", "greet_wave", "laugh", "thinking", "nod_yes", "shake_no",
                                    "shy_look_away", "excited_bounce", "sleepy", "listening_lean"}
    from_swift = {"idle", "listening", "thinking", "talking", "working", "waitingForYou", "happy", "sad", "sleeping",
                  "listeningForWakeWord"}  # AmikaCore PetState raw values
    assert all(set(c.states) <= from_swift for c in motion.CLIPS)


def test_cli_dry_run_motion_end_to_end(tmp_path):
    s = io.StringIO()
    rc = cli.main(["--out", str(tmp_path), "--dry-run", "motion", "--clips", "nod_yes", "--targets", "watch-40"],
                  out=Out(s), run_cmd=lambda a: "", free_of=lambda p: 100 * GIB, encoder=ENCODER)
    assert rc == 0, s.getvalue()
    m = json.loads((tmp_path / "dry-run" / "motion" / "watch-40" / "motion_manifest.json").read_text())
    assert motion.validate_manifest(m) == [] and "fake backend" in s.getvalue()


def test_manifest_fixture_for_amikacore_is_current(tmp_path):
    """AmikaCore/Tests decodes this fixture (MotionManifestTests); regenerate with UPDATE_FIXTURES=1."""
    fixture = Path(__file__).resolve().parents[2] / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "studio" / "motion_manifest.json"
    res, _ = run(tmp_path, clips=("idle_breath", "nod_yes", "laugh"), targets=("watch-41",),
                 )
    m = json.loads(res.manifests["watch-41"].read_text())
    for c in m["clips"]:  # bytes and hashes depend on the encoder build: the fixture fixes them
        c["bytes"], c["sha256"], c["codec"] = 1000, "0" * 64, "hevc"
        c["mouth_track"] = c["mouth_track"][:c["frame_count"]]
    m["bytes_total"] = 1000 * len(m["clips"])
    if os.environ.get("UPDATE_FIXTURES"):
        fixture.parent.mkdir(parents=True, exist_ok=True)
        fixture.write_text(json.dumps(m, separators=(",", ":")) + "\n")
    got = json.loads(fixture.read_text())
    assert set(got) == set(m) and [c["id"] for c in got["clips"]] == [c["id"] for c in m["clips"]]
    assert all(set(a) == set(b) for a, b in zip(got["clips"], m["clips"]))
    assert motion.validate_manifest(got) == []


def test_alive_manifest_without_regions_face_uses_the_padded_patch_union(tmp_path):
    folder = alive_dir(tmp_path) / "phone"
    m = json.loads((folder / "manifest.json").read_text())
    del m["regions"]
    m["layers"] = {"eyes": {"states": {"open": {"file": None}, "closed": {"file": "e.png", "x": 400, "y": 250, "width": 220, "height": 60}}},
                   "mouth": {"states": {"a": {"file": "m.png", "x": 460, "y": 400, "width": 100, "height": 40}}}}
    (folder / "manifest.json").write_text(json.dumps(m))
    look = motion.load_look(alive_dir=tmp_path / "alive")
    assert look.source == "alive+patch-union-face-box"
    x, y, w, h = look.face
    assert x < 400 and y < 250 and x + w > 620 and y + h > 440  # covers both, with padding


def test_watch_budget_defaults_to_spec_4_5_and_the_cli_can_change_it(tmp_path):
    assert motion.WATCH_BUDGET == 204_800
    s = io.StringIO()
    rc = cli.main(["--out", str(tmp_path), "--dry-run", "motion", "--clips", "nod_yes", "--targets", "watch-40",
                   "--watch-budget", "500000"], out=Out(s), run_cmd=lambda a: "", free_of=lambda p: 100 * GIB, encoder=ENCODER)
    assert rc == 0
    assert json.loads((tmp_path / "dry-run" / "motion" / "watch-40" / "motion_manifest.json").read_text())["budget_bytes"] == 500000
