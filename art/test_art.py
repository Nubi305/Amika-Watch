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


@pytest.fixture(autouse=True)
def no_local_settings(monkeypatch):
    """Keep a real art/private/local.json on this machine out of the tests."""
    monkeypatch.setattr(generate, "LOCAL_SETTINGS", "__no_local_settings_in_tests__.json")


@pytest.fixture
def ref(tmp_path):
    p = tmp_path / "ref.png"
    Image.new("RGB", (64, 64), (250, 220, 230)).save(p)
    return p


def test_reference_is_required(capsys):
    assert generate.main(["--dry-run"]) == 2
    assert "no reference" in capsys.readouterr().err


def test_dry_run_prints_defaults_and_loads_nothing(ref, capsys):
    before = {m for m in ("torch", "diffusers") if m in sys.modules}
    assert generate.main(["--reference", str(ref), "--dry-run"]) == 0
    s = json.loads(capsys.readouterr().out)
    assert s["base_model"] == "cagliostrolab/animagine-xl-4.0"
    assert s["ip_adapter"].endswith("ip-adapter-plus-face_sdxl_vit-h.safetensors")
    assert len(s["base_revision"]) == 40 and len(s["ip_adapter_revision"]) == 40
    assert s["seed"] == generate.DEFAULT_SEED
    assert (s["width"], s["height"]) == (832, 832)
    assert "masterpiece" in s["prompt"] and "nsfw" in s["negative"]
    assert {m for m in ("torch", "diffusers") if m in sys.modules} == before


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
    with Image.open(out) as im:
        assert (im.size, im.mode) == ((240, 240), "RGBA")
    # opaque, so the state checker (which wants transparency) rejects it
    assert any("transparent" in m for m in check_sizes.check([out]))


def test_downscale_crops_non_square_instead_of_stretching(tmp_path):
    from PIL import ImageDraw
    src = tmp_path / "tall.png"
    im = Image.new("RGB", (832, 1216), "white")
    ImageDraw.Draw(im).ellipse((216, 408, 616, 808), fill="black")  # centred 400px circle
    im.save(src)
    with Image.open(generate.downscale(src, tmp_path / "s.png")) as small:
        bbox = small.convert("L").point(lambda v: 255 if v < 128 else 0).getbbox()
    w, h = bbox[2] - bbox[0], bbox[3] - bbox[1]
    assert abs(w - h) <= 2, (w, h)


def _square(path, size=(240, 240), mode="RGBA", fmt="PNG"):
    # Image.new in RGBA is fully transparent (0,0,0,0)
    Image.new(mode, size).save(path, format=fmt)
    return path


def test_check_sizes_flags_opaque_rgba(tmp_path):
    p = tmp_path / "opaque.png"
    Image.new("RGBA", (240, 240), (255, 255, 255, 255)).save(p)
    assert any("transparent" in m for m in check_sizes.check([p]))


def test_check_sizes_passes_six_small_states(tmp_path):
    states = ["idle", "listening", "thinking", "talking", "happy", "alert", "sad"]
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


def _readme_settings():
    """Rows of the README's '## Settings (defaults)' table, as {name: value}."""
    text = (Path(generate.ART_DIR) / "README.md").read_text()
    section = text.split("## Settings (defaults)", 1)[1].split("\n## ", 1)[0]
    rows = {}
    for line in section.splitlines():
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) == 2 and cells[0] not in ("Setting", "") and not cells[0].startswith("-"):
            rows[cells[0]] = cells[1]
    return rows


def _code(cell):
    """First `backticked` value in a table cell."""
    return cell.split("`")[1]


def test_readme_settings_table_matches_script_defaults():
    rows = _readme_settings()
    assert _code(rows["Base model"]) == f"{generate.BASE_MODEL}@{generate.BASE_REVISION}"
    assert _code(rows["IP-Adapter"]) == (f"{generate.IP_ADAPTER_REPO}/{generate.IP_ADAPTER_SUBFOLDER}/"
                                         f"{generate.IP_ADAPTER_WEIGHT}@{generate.IP_ADAPTER_REVISION}")
    assert int(_code(rows["Seed"])) == generate.DEFAULT_SEED
    assert _code(rows["Size"]) == f"{generate.DEFAULT_SIZE}x{generate.DEFAULT_SIZE}"
    assert int(_code(rows["Steps"])) == generate.DEFAULT_STEPS
    assert float(_code(rows["Guidance (CFG)"])) == generate.DEFAULT_GUIDANCE
    assert float(_code(rows["IP-Adapter scale"])) == generate.DEFAULT_IP_SCALE
    assert _code(rows["Scheduler"]) == "EulerAncestralDiscreteScheduler"
    assert _code(rows["Prompt"]) == generate.DEFAULT_PROMPT
    assert _code(rows["Negative"]) == generate.DEFAULT_NEGATIVE


# ---- generate() wiring with stubbed torch / diffusers / transformers (no weights) ----

import subprocess
import types


def _stub_ml_modules(monkeypatch, calls):
    from PIL import Image as _Image

    torch = types.ModuleType("torch")
    torch.float16, torch.float32 = "fp16", "fp32"
    torch.cuda = types.SimpleNamespace(is_available=lambda: False)

    class Generator:
        def __init__(self, device):
            calls["generator_device"] = device

        def manual_seed(self, seed):
            calls["seed"] = seed
            return self
    torch.Generator = Generator

    class Pipe:
        scheduler = types.SimpleNamespace(config={})

        @classmethod
        def from_pretrained(cls, repo, **kw):
            calls["base"] = (repo, kw.get("revision"), kw.get("torch_dtype"))
            return cls()

        def load_ip_adapter(self, repo, **kw):
            calls["ip_adapter"] = (repo, kw)

        def set_ip_adapter_scale(self, s):
            calls["ip_scale"] = s

        def to(self, device):
            calls["device"] = device
            return self

        def __call__(self, **kw):
            calls["call"] = kw
            return types.SimpleNamespace(images=[_Image.new("RGB", (kw["width"], kw["height"]), "white")])

    class Sched:
        @classmethod
        def from_config(cls, config):
            calls["scheduler"] = cls.__name__
            return cls()

    diffusers = types.ModuleType("diffusers")
    diffusers.StableDiffusionXLPipeline = Pipe
    diffusers.EulerAncestralDiscreteScheduler = Sched
    dutils = types.ModuleType("diffusers.utils")
    dutils.load_image = lambda p: _Image.open(p)
    diffusers.utils = dutils

    transformers = types.ModuleType("transformers")

    class Enc:
        @classmethod
        def from_pretrained(cls, repo, **kw):
            calls["encoder"] = (repo, kw)
            return cls()
    transformers.CLIPVisionModelWithProjection = Enc

    for name, mod in {"torch": torch, "diffusers": diffusers, "diffusers.utils": dutils,
                      "transformers": transformers}.items():
        monkeypatch.setitem(sys.modules, name, mod)


def _gen_args(ref, out, *extra):
    args = generate.build_parser().parse_args(
        ["--reference", str(ref), "--out", str(out), "--width", "64", "--height", "96", *extra])
    assert generate.resolve(args) == [] and generate.validate(args) == []
    return args


def test_generate_runs_without_resource_module(monkeypatch, ref, tmp_path):
    """B1: `resource` does not exist on Windows; generate() must still run."""
    calls = {}
    _stub_ml_modules(monkeypatch, calls)
    monkeypatch.setitem(sys.modules, "resource", None)  # import resource -> ImportError
    result = generate.generate(_gen_args(ref, tmp_path / "hero.png"))
    assert Path(result["out"]).is_file() and Path(result["small"]).is_file()
    assert result["peak_rss_mb"] is None or result["peak_rss_mb"] > 0
    assert calls["device"] == "cpu" and calls["seed"] == generate.DEFAULT_SEED
    assert calls["ip_scale"] == generate.DEFAULT_IP_SCALE
    assert calls["ip_adapter"][1]["weight_name"] == generate.IP_ADAPTER_WEIGHT
    assert calls["ip_adapter"][1]["revision"] == generate.IP_ADAPTER_REVISION
    assert calls["base"][:2] == (generate.BASE_MODEL, generate.BASE_REVISION)


def test_generate_uses_euler_ancestral(monkeypatch, ref, tmp_path):
    calls = {}
    _stub_ml_modules(monkeypatch, calls)
    generate.generate(_gen_args(ref, tmp_path / "hero.png"))
    assert calls["scheduler"] == "Sched"  # EulerAncestralDiscreteScheduler stub


# ---- B2: the committed default prompt describes no one ----

OPENAMIKA_LOOK = ["pink hair", "twintails", "ahoge", "blue eyes", "light blue ribbons",
                  "kimono", "amika"]


def test_default_prompt_is_a_neutral_placeholder():
    p = generate.DEFAULT_PROMPT.lower()
    for tag in OPENAMIKA_LOOK:
        assert tag not in p, tag
    tags = [t.strip() for t in p.split(",")]
    for t in tags:  # no "<colour> hair", "<colour> eyes", hairstyle or skin tags
        assert not t.endswith((" hair", " eyes", " skin")) and "tail" not in t, t
    assert "safe" in tags  # Animagine 4 rating tag


def test_local_prompt_file_overrides_placeholder(monkeypatch, tmp_path, capsys):
    private = tmp_path / "private"
    private.mkdir()
    Image.new("RGB", (8, 8)).save(private / "ref.png")
    (private / "local.json").write_text(json.dumps(
        {"reference": "ref.png", "prompt": "1girl, local prompt", "negative": "local neg", "seed": 5}))
    monkeypatch.setattr(generate, "REPO_ROOT", tmp_path)
    monkeypatch.setattr(generate, "ART_DIR", tmp_path)
    monkeypatch.setattr(generate, "PRIVATE_DIR", private)
    monkeypatch.setattr(generate, "OUT_DIR", tmp_path / "out")
    monkeypatch.setattr(generate, "LOCAL_SETTINGS", "local.json")
    assert generate.main(["--dry-run"]) == 0
    s = json.loads(capsys.readouterr().out)
    assert (s["prompt"], s["negative"], s["seed"]) == ("1girl, local prompt", "local neg", 5)
    assert s["reference"] == str(private / "ref.png")
    # the command line still wins over the local file
    assert generate.main(["--dry-run", "--seed", "9"]) == 0
    assert json.loads(capsys.readouterr().out)["seed"] == 9


# ---- every reference and output path is git-ignored ----

def _ignored(rel):
    r = subprocess.run(["git", "check-ignore", "-q", "--no-index", rel],
                       cwd=generate.REPO_ROOT, capture_output=True)
    return r.returncode == 0


@pytest.mark.parametrize("rel", [
    "art/private/ref.png", "art/private/local.json", "art/private/IMG_0001.HEIC",
    "art/out/amika_hero.png", "art/out/amika_hero_240.png", "art/out/states/idle.png",
    "art/IMG_0001.JPG", "art/ref.heic", "art/ref.PNG", "art/photo.jpeg", "art/x.webp",
    "art/x.gif", "art/x.tiff", "art/x.bmp", "art/x.heif", "art/x.mp4", "art/x.mov",
])
def test_reference_and_output_paths_are_git_ignored(rel):
    assert _ignored(rel), f"{rel} is not git-ignored"


@pytest.mark.parametrize("rel", ["art/generate.py", "art/check_sizes.py", "art/test_art.py",
                                 "art/README.md", "art/PIPELINE.md", "art/requirements.txt",
                                 "art/.gitignore"])
def test_art_sources_are_not_ignored(rel):
    assert not _ignored(rel), rel


def test_default_output_paths_are_git_ignored(ref):
    args = generate.build_parser().parse_args(["--reference", str(ref)])
    generate.resolve(args)
    out = Path(args.out).resolve()
    small = out.with_name(out.stem + "_240.png")
    for p in (out, small, generate.PRIVATE_DIR / "local.json"):
        assert _ignored(str(p.relative_to(generate.REPO_ROOT))), p


def test_out_inside_repo_outside_ignored_dirs_is_refused(ref, capsys):
    bad = generate.REPO_ROOT / "AmikaWatch" / "amika_idle.png"
    assert generate.main(["--reference", str(ref), "--out", str(bad), "--dry-run"]) == 2
    assert "--out" in capsys.readouterr().err
