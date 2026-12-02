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
    assert seethrough.check_code(code) == []
    (code / "common").mkdir()
    (code / "common" / "cv2.py").write_text("raise SystemExit('shadowed')\n")
    assert "common/cv2.py" in seethrough.check_code(code)[0]
    (code / ".gitignore").write_text("common/\n")      # an ignore rule must not hide it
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

    def apply_layerdiff(self, imgp, pretrained, save_dir, seed, resolution, num_inference_steps, group_offload):
        assert self.layerdiff_pipeline == "LD" and self.marigold_pipeline is None
        self.calls.append(("layerdiff", resolution, num_inference_steps, seed))
        out = Path(save_dir) / Path(imgp).stem
        out.mkdir(parents=True, exist_ok=True)
        for tag, box in (("face", (30, 20, 70, 80)), ("irides", (40, 40, 60, 46))):
            a = np.zeros((96, 96, 4), np.uint8)
            a[box[1]:box[3], box[0]:box[2]] = 255
            Image.fromarray(a, "RGBA").save(out / f"{tag}.png")
        Image.fromarray(np.zeros((96, 96, 4), np.uint8), "RGBA").save(out / "src_img.png")

    def apply_marigold(self, imgp, pretrained, save_dir, seed, resolution, group_offload):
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


def test_readme_credits_see_through():
    text = (ART / "README.md").read_text()
    for needle in ("See-through", "OpenRAIL++-M", "Apache-2.0", seethrough.SEETHROUGH_COMMIT,
                   *(rev for _, rev in seethrough.MODELS.values())):
        assert needle in text, needle


class FakePipe:
    def __init__(self):
        self.offloaded = []

    def enable_group_offload(self, device, num_blocks_per_group):
        self.offloaded.append((device, num_blocks_per_group))


@pytest.mark.parametrize("flag", [False, True])
def test_group_offload_is_applied_to_the_pipelines_we_load(flag):
    """Review B2: See-through's own flag only acts inside the load we skip, so
    the wrapper must apply it to the pipelines it hands over."""
    p = FakePipe()
    assert seethrough.offload(p, "cuda", flag) is p
    assert p.offloaded == ([("cuda", 1)] if flag else [])


def test_main_passes_group_offload_to_the_loader(portrait, monkeypatch):
    seen = {}

    def fake_load(code_dir, weights_dir, device, dtype_name="bfloat16", group_offload=False):
        seen["group_offload"] = group_offload
        raise SystemExit(0)

    monkeypatch.setattr(seethrough, "load_backend", fake_load)
    monkeypatch.setattr(seethrough, "check_code", lambda d: [])
    monkeypatch.setattr(seethrough, "verify_weights", lambda d: [])
    monkeypatch.setattr(seethrough, "device_report", lambda d: {"device": "cuda"})
    with pytest.raises(SystemExit):
        seethrough.main(["--image", str(portrait), "--out", str(portrait.parent / "o"), "--group-offload"])
    assert seen == {"group_offload": True}


def test_load_backend_offloads_both_pipelines_when_asked():
    """The two factories in load_backend end in offload(); a source check, since
    building them needs See-through's code and the weights."""
    import inspect
    src = inspect.getsource(seethrough.load_backend)
    assert src.count("return offload(p, device, group_offload)") == 2
