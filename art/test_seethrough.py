"""Tests for art/seethrough.py. No model, no GPU and no See-through code: its
inference_utils module is faked, so CI checks the pins, the refusals and the glue."""
from __future__ import annotations

import json
import subprocess
import sys
import types
from pathlib import Path

import numpy as np
import pytest
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alive  # noqa: E402
import seethrough  # noqa: E402

ART = Path(alive.ART_DIR)


def test_pins_cover_code_and_every_weight_file():
    assert len(seethrough.SEETHROUGH_COMMIT) == 40
    assert set(seethrough.MODELS) == set(seethrough.WEIGHT_SHA256) == {"layerdiff3d", "marigold"}
    for name, (repo, rev) in seethrough.MODELS.items():
        assert "/" in repo and len(rev) == 40, name
        pins = seethrough.WEIGHT_SHA256[name]
        assert all(len(h) == 64 and int(h, 16) >= 0 for h in pins.values())
        assert not any(f.endswith((".bin", ".pt", ".ckpt", ".pth")) for f in pins), "pickle weights"
        assert "model_index.json" in pins and "unet/diffusion_pytorch_model.safetensors" in pins
    assert "trans_vae/diffusion_pytorch_model.safetensors" in seethrough.WEIGHT_SHA256["layerdiff3d"]


def test_never_points_at_a_hosted_demo():
    """D-009: the hosted demos would upload the portrait; the tool knows no URL to them."""
    src = (ART / "seethrough.py").read_text()
    assert "huggingface.co/spaces" not in src and "modelscope.cn" not in src


def test_verify_weights_flags_missing_and_altered_files(tmp_path, monkeypatch):
    d = tmp_path / "layerdiff3d"
    d.mkdir()
    (d / "a.json").write_text("{}")
    monkeypatch.setattr(seethrough, "WEIGHT_SHA256", {"layerdiff3d": {
        "a.json": alive.sha256_file(d / "a.json"), "unet/w.safetensors": "0" * 64}})
    assert seethrough.verify_weights(tmp_path) == ["layerdiff3d: missing unet/w.safetensors"]
    (d / "a.json").write_text('{"x": 1}')
    assert "layerdiff3d: sha256 mismatch: a.json" in seethrough.verify_weights(tmp_path)


def _git(cwd, *args):
    subprocess.run(["git", "-C", str(cwd), "-c", "user.email=t@t", "-c", "user.name=t", *args],
                   check=True, capture_output=True)


def test_check_code_wants_the_pinned_commit_unchanged(tmp_path, monkeypatch):
    assert "no See-through checkout" in seethrough.check_code(tmp_path / "none")[0]
    code = tmp_path / "code"
    code.mkdir()
    _git(code, "init", "-q")
    (code / "f.py").write_text("x = 1\n")
    _git(code, "add", "f.py")
    _git(code, "commit", "-q", "-m", "c")
    assert "pinned" in seethrough.check_code(code)[0]
    head = subprocess.run(["git", "-C", str(code), "rev-parse", "HEAD"], capture_output=True,
                          text=True).stdout.strip()
    monkeypatch.setattr(seethrough, "SEETHROUGH_COMMIT", head)
    assert seethrough.check_code(code) == []
    (code / "workspace.png").write_bytes(b"untracked output is fine")
    (code / "__pycache__").mkdir()
    (code / "__pycache__" / "f.cpython-312.pyc").write_bytes(b"python's own cache is fine")
    assert seethrough.check_code(code) == []
    # An untracked module would shadow a real package once code/common is first on sys.path.
    (code / "common").mkdir()
    (code / "common" / "cv2.py").write_text("print('not opencv')\n")
    assert "common/cv2.py" in seethrough.check_code(code)[0]
    (code / ".gitignore").write_text("common/\n")      # ignored files import just the same
    _git(code, "add", ".gitignore")
    _git(code, "commit", "-q", "-m", "ignore")
    monkeypatch.setattr(seethrough, "SEETHROUGH_COMMIT", subprocess.run(
        ["git", "-C", str(code), "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip())
    assert "common/cv2.py" in seethrough.check_code(code)[0]
    (code / "common" / "cv2.py").unlink()
    assert seethrough.check_code(code) == []
    (code / "f.py").write_text("x = 2  # patched\n")
    assert "changed" in seethrough.check_code(code)[0]


@pytest.fixture
def portrait(tmp_path):
    img = np.zeros((96, 96, 4), np.uint8)
    img[20:80, 30:70] = (240, 200, 190, 255)
    p = tmp_path / "hero.png"
    Image.fromarray(img, "RGBA").save(p)
    return p


def test_dry_run_prints_the_pinned_plan_and_loads_nothing(portrait, capsys):
    assert seethrough.main(["--image", str(portrait), "--out", str(portrait.parent / "o"), "--dry-run"]) == 0
    plan = json.loads(capsys.readouterr().out)
    assert plan["code"].endswith("@" + seethrough.SEETHROUGH_COMMIT)
    assert plan["weights"]["marigold"].endswith(seethrough.MODELS["marigold"][1])
    assert not (portrait.parent / "o").exists()


@pytest.mark.parametrize("argv, msg", [
    ([], "pass --image, --fetch or --check"),
    (["--image", "nope.png"], "image not found"),
    (["--image", "{img}", "--resolution", "1000"], "multiple of 64"),
    (["--image", "{img}", "--steps", "0"], "at least 1"),
    (["--image", "{img}", "--out", str(alive.REPO_ROOT / "art" / "st_out")], "art/out"),
])
def test_refuses_bad_options_and_repo_paths(portrait, capsys, argv, msg):
    argv = [a.replace("{img}", str(portrait)) for a in argv]
    assert seethrough.main(argv + ["--dry-run"]) == 2
    assert msg in capsys.readouterr().err


class FakeInferenceUtils(types.SimpleNamespace):
    """Stands in for See-through's common/utils/inference_utils.py: records the
    calls and writes layer PNGs and a PSD where the real one would."""

    def __init__(self):
        super().__init__(layerdiff_pipeline=None, marigold_pipeline=None, calls=[])

    def apply_layerdiff(self, imgp, pretrained, save_dir, seed, resolution, num_inference_steps):
        assert self.layerdiff_pipeline == "LD" and self.marigold_pipeline is None
        self.calls.append(("layerdiff", resolution, num_inference_steps, seed))
        out = Path(save_dir) / Path(imgp).stem
        out.mkdir(parents=True, exist_ok=True)
        for tag, box in (("face", (30, 20, 70, 80)), ("irides", (40, 40, 60, 46))):
            a = np.zeros((96, 96, 4), np.uint8)
            a[box[1]:box[3], box[0]:box[2]] = 255
            Image.fromarray(a, "RGBA").save(out / f"{tag}.png")
        Image.fromarray(np.zeros((96, 96, 4), np.uint8), "RGBA").save(out / "src_img.png")

    def apply_marigold(self, imgp, pretrained, save_dir, seed, resolution):
        assert self.marigold_pipeline == "MG" and self.layerdiff_pipeline is None
        self.calls.append(("marigold", resolution))

    def further_extr(self, srcd, rotate, save_to_psd, tblr_split):
        assert save_to_psd and not rotate
        self.calls.append(("psd",))
        (Path(srcd) / "layers.psd").write_bytes(b"8BPS")


def test_run_loads_one_model_at_a_time_and_reports(portrait, capsys):
    iu = FakeInferenceUtils()
    out = portrait.parent / "out"
    rc = seethrough.main(["--image", str(portrait), "--out", str(out), "--resolution", "512", "--steps", "4"],
                         backend=lambda args: (iu, lambda: "LD", lambda: "MG"))
    assert rc == 0
    assert [c[0] for c in iu.calls] == ["layerdiff", "marigold", "psd"]
    assert iu.calls[0] == ("layerdiff", 512, 4, seethrough.DEFAULT_SEED)
    assert iu.layerdiff_pipeline is None and iu.marigold_pipeline is None   # released
    report = json.loads((out / "hero" / "report.json").read_text())
    assert report["psd"] == ["layers.psd"] and seethrough.CREDIT in report["credits"]
    face = next(l for l in report["layers"] if l["file"] == "face.png")
    assert (face["x"], face["y"], face["width"], face["height"]) == (30, 20, 40, 60)
    assert "src_img.png" not in {l["file"] for l in report["layers"]}   # empty layers are left out
    assert set(report["timing"]) == {"layerdiff", "marigold", "psd"}


class FakePipeline:
    """A diffusers pipeline as load_backend uses it: records where it was moved
    and whether group offload was turned on."""

    def __init__(self, log, name):
        self.log, self.name = log, name
        for part in ("vae", "trans_vae", "unet", "text_encoder", "text_encoder_2"):
            setattr(self, part, types.SimpleNamespace(to=lambda part=part, **kw: log.append((name, part, kw["device"]))))

    def to(self, **kw):
        self.log.append((self.name, "to", kw["device"]))

    def enable_group_offload(self, device, num_blocks_per_group):
        self.log.append((self.name, "group_offload", device, num_blocks_per_group))


@pytest.fixture
def fake_see_through(monkeypatch):
    """torch and See-through's modules as load_backend imports them."""
    log = []

    def cls(name):
        return type(name, (), {"from_pretrained": classmethod(
            lambda c, path, **kw: FakePipeline(log, name) if "Pipeline" in name else name)})
    mods = {
        "torch": types.SimpleNamespace(bfloat16="bf16"),
        "utils": types.ModuleType("utils"),
        "utils.inference_utils": types.SimpleNamespace(layerdiff_pipeline=None, marigold_pipeline=None),
        "modules": types.ModuleType("modules"),
        "modules.layerdiffuse": types.ModuleType("modules.layerdiffuse"),
        "modules.layerdiffuse.diffusers_kdiffusion_sdxl": types.SimpleNamespace(
            KDiffusionStableDiffusionXLPipeline=cls("KDiffusionStableDiffusionXLPipeline")),
        "modules.layerdiffuse.vae": types.SimpleNamespace(TransparentVAE=cls("TransparentVAE")),
        "modules.layerdiffuse.layerdiff3d": types.SimpleNamespace(UNetFrameConditionModel=cls("UNet")),
        "modules.marigold": types.SimpleNamespace(MarigoldDepthPipeline=cls("MarigoldDepthPipeline")),
    }
    mods["utils"].inference_utils = mods["utils.inference_utils"]
    for k, v in mods.items():
        monkeypatch.setitem(sys.modules, k, v)
    monkeypatch.setattr(sys, "path", list(sys.path))
    return log


def test_group_offload_is_applied_to_both_pipelines_after_loading(tmp_path, fake_see_through):
    """Review B2: See-through's loaders are skipped (the pipelines are preset), so
    the tool itself must turn group offload on, as those loaders would have."""
    log = fake_see_through
    _, make_ld, make_mg = seethrough.load_backend(tmp_path / "code", tmp_path, "cuda", group_offload=True)
    make_ld()
    make_mg()
    for name in ("KDiffusionStableDiffusionXLPipeline", "MarigoldDepthPipeline"):
        mine = [e for e in log if e[0] == name]
        assert mine[-1] == (name, "group_offload", "cuda", 1), mine     # after every .to(device)
        assert len(mine) > 1 and all(e[2] == "cuda" for e in mine[:-1])


def test_without_the_flag_nothing_is_offloaded(tmp_path, fake_see_through):
    _, make_ld, make_mg = seethrough.load_backend(tmp_path / "code", tmp_path, "cuda")
    make_ld()
    make_mg()
    assert fake_see_through and not [e for e in fake_see_through if e[1] == "group_offload"]


def test_main_passes_the_flag_to_the_loader(portrait, monkeypatch, capsys):
    seen = {}
    iu = FakeInferenceUtils()

    def load_backend(code, weights, device, group_offload=False):
        seen.update(device=device, group_offload=group_offload)
        return iu, lambda: "LD", lambda: "MG"
    monkeypatch.setattr(seethrough, "load_backend", load_backend)
    monkeypatch.setattr(seethrough, "check_code", lambda d: [])
    monkeypatch.setattr(seethrough, "verify_weights", lambda d: [])
    monkeypatch.setattr(seethrough, "device_report", lambda d: {"device": "cuda", "gpu": "fake", "vram_gb": 12.0})
    out = portrait.parent / "out"
    assert seethrough.main(["--image", str(portrait), "--out", str(out), "--group-offload"]) == 0
    assert seen == {"device": "cuda", "group_offload": True}
    assert json.loads(capsys.readouterr().out)["plan"]["group_offload"] is True
    # on the CPU there is nothing to offload to: refused, not silently ignored
    monkeypatch.setattr(seethrough, "device_report", lambda d: {"device": "cpu"})
    assert seethrough.main(["--image", str(portrait), "--out", str(out), "--group-offload", "--allow-cpu"]) == 2
    assert "needs a GPU" in capsys.readouterr().err


def test_vram_figures_are_the_authors_not_ours():
    """R-002: no VRAM number is measured here; every one is credited to the authors."""
    for name in ("seethrough.py", "README.md"):
        for line in (ART / name).read_text().splitlines():
            if "GB" in line and ("VRAM" in line or "group" in line.lower()):
                assert "authors" in line or "not measured" in line, f"{name}: {line.strip()}"


def test_readme_credits_see_through():
    text = (ART / "README.md").read_text()
    for needle in ("See-through", "OpenRAIL++-M", "Apache-2.0", seethrough.SEETHROUGH_COMMIT,
                   *(rev for _, rev in seethrough.MODELS.values())):
        assert needle in text, needle
