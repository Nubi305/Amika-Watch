"""Tests for art/generate.py argument handling and art/check_sizes.py.

No model is loaded and no portrait is generated: images here are synthetic
solid-colour squares made by the test in a temporary folder.
"""
import json
import sys
from pathlib import Path

import pytest
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import check_sizes  # noqa: E402
import generate  # noqa: E402


@pytest.fixture
def ref(tmp_path):
    p = tmp_path / "ref.png"
    Image.new("RGB", (64, 64), (250, 220, 230)).save(p)
    return p


def test_reference_is_required(capsys):
    with pytest.raises(SystemExit):
        generate.build_parser().parse_args([])


def test_dry_run_prints_defaults_and_loads_nothing(ref, capsys):
    assert generate.main(["--reference", str(ref), "--dry-run"]) == 0
    s = json.loads(capsys.readouterr().out)
    assert s["base_model"] == "cagliostrolab/animagine-xl-4.0"
    assert s["ip_adapter"].endswith("ip-adapter-plus-face_sdxl_vit-h.safetensors")
    assert len(s["base_revision"]) == 40 and len(s["ip_adapter_revision"]) == 40
    assert s["seed"] == generate.DEFAULT_SEED
    assert (s["width"], s["height"]) == (832, 832)
    assert "masterpiece" in s["prompt"] and "nsfw" in s["negative"]
    assert "torch" not in sys.modules and "diffusers" not in sys.modules


def test_prompt_and_negative_override(ref, capsys):
    assert generate.main(["--reference", str(ref), "--prompt", "1girl, smile",
                          "--negative", "lowres", "--seed", "7", "--dry-run"]) == 0
    s = json.loads(capsys.readouterr().out)
    assert (s["prompt"], s["negative"], s["seed"]) == ("1girl, smile", "lowres", 7)


def test_missing_reference_is_refused(tmp_path, capsys):
    assert generate.main(["--reference", str(tmp_path / "nope.png"), "--dry-run"]) == 2
    assert "reference not found" in capsys.readouterr().err


def test_reference_inside_repo_outside_private_is_refused(capsys):
    # A file that exists in the repository but not under art/private/.
    assert generate.main(["--reference", generate.__file__, "--dry-run"]) == 2
    assert "inside the repository" in capsys.readouterr().err


def test_reference_in_art_private_is_allowed(monkeypatch, tmp_path, capsys):
    private = tmp_path / "private"
    private.mkdir()
    p = private / "ref.png"
    Image.new("RGB", (8, 8)).save(p)
    monkeypatch.setattr(generate, "REPO_ROOT", tmp_path)
    monkeypatch.setattr(generate, "PRIVATE_DIR", private)
    assert generate.main(["--reference", str(p), "--dry-run"]) == 0


@pytest.mark.parametrize("extra,msg", [
    (["--steps", "0"], "--steps"),
    (["--width", "830"], "--width"),
    (["--height", "32"], "--height"),
    (["--ip-scale", "2"], "--ip-scale"),
    (["--guidance", "0"], "--guidance"),
    (["--prompt", "  "], "--prompt"),
])
def test_bad_values_are_refused(ref, capsys, extra, msg):
    assert generate.main(["--reference", str(ref), "--dry-run", *extra]) == 2
    assert msg in capsys.readouterr().err


def test_gitignore_keeps_private_and_out_out_of_git():
    lines = (Path(generate.ART_DIR) / ".gitignore").read_text().splitlines()
    assert "private/" in lines and "out/" in lines


def test_downscale_makes_240_rgba(tmp_path):
    src = tmp_path / "big.png"
    Image.new("RGB", (832, 832), (200, 220, 255)).save(src)
    out = generate.downscale(src, tmp_path / "small.png")
    assert check_sizes.check([out]) == []


def _square(path, size=(240, 240), mode="RGBA", fmt="PNG"):
    Image.new(mode, size).save(path, format=fmt)
    return path


def test_check_sizes_passes_six_small_states(tmp_path):
    states = ["idle", "listening", "thinking", "talking", "happy", "alert"]
    paths = [_square(tmp_path / f"{s}.png") for s in states]
    assert check_sizes.check(paths) == []
    assert check_sizes.main([str(p) for p in paths]) == 0


def test_check_sizes_flags_wrong_size_mode_and_format(tmp_path):
    problems = check_sizes.check([
        _square(tmp_path / "a.png", size=(256, 240)),
        _square(tmp_path / "b.png", mode="RGB"),
        _square(tmp_path / "c.png", mode="RGB", fmt="JPEG"),
    ])
    text = "\n".join(problems)
    assert "size 256x240" in text and "mode RGB" in text and "format JPEG" in text


def test_check_sizes_flags_budget(tmp_path):
    p = _square(tmp_path / "a.png")
    assert any("budget" in m for m in check_sizes.check([p], budget=10))


def test_check_sizes_flags_missing_and_empty(tmp_path):
    assert check_sizes.check([]) == ["no files given"]
    assert "not found" in check_sizes.check([tmp_path / "x.png"])[0]
    assert check_sizes.main([str(tmp_path / "x.png")]) == 1


def test_readme_matches_script_defaults():
    readme = (Path(generate.ART_DIR) / "README.md").read_text()
    for value in (generate.BASE_REVISION, generate.IP_ADAPTER_REVISION, generate.IP_ADAPTER_WEIGHT,
                  str(generate.DEFAULT_SEED), str(generate.DEFAULT_STEPS),
                  f"{generate.DEFAULT_SIZE} x {generate.DEFAULT_SIZE}",
                  str(generate.DEFAULT_GUIDANCE), str(generate.DEFAULT_IP_SCALE)):
        assert value in readme, value
