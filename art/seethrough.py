#!/usr/bin/env python3
"""Split a portrait into depth-ordered, inpainted layers with See-through, locally.

The third alive-art method (D-27; docs/REUSE.md section 1 item 5): See-through
(shitagaki-lab, SIGGRAPH 2026) turns one anime illustration into up to 23 layers
(front and back hair, face, eye whites, irises, lashes, brows, mouth, clothes...),
each inpainted where others covered it, with a depth order, and saves a PSD that
Anime2.5DRig (MIT) can rig. The runtime session does the rig.

Runs ONLY here, on the PC, from a pinned commit of the code and hash-pinned
weights. Never its Hugging Face Space or ModelScope demo: those would upload the
portrait (D-009). Needs an NVIDIA GPU. VRAM is not measured here.
For their own script the authors give 12-16 GB at 1280 px in bf16, and
the authors give about 10 GB with group offload. --group-offload turns the same
diffusers group offload on for both pipelines here. On CPU it is not measured;
--allow-cpu lets you try.

    python art/seethrough.py --fetch                 # code + weights into art/private/seethrough, verified
    python art/seethrough.py --check                 # ready? (code, weights, GPU); exit 0 = yes
    python art/seethrough.py --image art/private/hero_rgba.png    # -> art/out/alive/seethrough/<name>/
    python art/seethrough.py --image ... --dry-run   # the plan; loads nothing

Set up the Python environment from art/requirements-seethrough.txt (its own,
separate from requirements.txt: See-through pins diffusers 0.37 and transformers 5.0).
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alive  # noqa: E402

SEETHROUGH_GIT = "https://github.com/shitagaki-lab/see-through.git"
SEETHROUGH_COMMIT = "fc4440db7c076518e313f378e28b1504e9886a95"   # main on 2026-12-02 (2026-11-14)
MODELS = {   # name -> (Hugging Face repo, pinned revision)
    "layerdiff3d": ("layerdifforg/seethroughv0.0.2_layerdiff3d", "4477e6ce529bc6a141732e1a55a4932176db3b89"),
    "marigold": ("layerdifforg/seethroughv0.0.1_marigold", "4f4ffc46050b6feb764b628859968a26e76e6b6a"),
}
# Every file of both repos at those revisions, hashed after download on 2026-12-02; each
# weight file also matched the Hub's LFS sha256.
WEIGHT_SHA256 = {
    "layerdiff3d": {
        ".gitattributes": "11ad7efa24975ee4b0c3c3a38ed18737f0658a5f75a0a96787b576a78a023361",
        "LICENSE": "57e3460bc137b2490f406933e384f871c42bd553f63c95028f8ced694b2d8985",
        "NOTICE": "25419f9bb964f83d0dedaa753c018ff14bc26ccfa2908525588385b811eaf84f",
        "README.md": "3deb5cb4d8d3653be69dfeb6a73d4e9f67dca2580bb48617483f1d36459b5f8a",
        "model_index.json": "694e1737bd7fadbefbd09cc26f30add5d5101ec0f877f3cc546471b130362ecf",
        "scheduler/scheduler_config.json": "5e6ec01fb7a66422914d3c082504d0912ba6611aa2b5c6bb1da1038bf58d423e",
        "text_encoder/config.json": "1dfd8a8a934ab14483bb5127bc4fe9bd26e3d8aaa6798e6ede950fee54975ebf",
        "text_encoder/model.safetensors": "e4c36502d1f3fca20e6a8db3af2ab8213bb59178a5ff77aab086f0992cd0237d",
        "text_encoder_2/config.json": "f441ebed4168e0fde5fbac6fee15da75d65ade0f2f497bd1f8c2ab2640dcb2dd",
        "text_encoder_2/model.safetensors": "b361da6fb93514411949c779d3abd7684e19900a6e566eaf64ea5a3697b23a21",
        "tokenizer/merges.txt": "9fd691f7c8039210e0fced15865466c65820d09b63988b0174bfe25de299051a",
        "tokenizer/special_tokens_map.json": "a46982c1c09487f4ba4118d4d491a01d7e1b3a9e457662aa93f7c7159f11eaf7",
        "tokenizer/tokenizer_config.json": "d650e9eaa38ed46fc61c1d218f8133101c552ebf4d752d8c1707479d361943ed",
        "tokenizer/vocab.json": "e089ad92ba36837a0d31433e555c8f45fe601ab5c221d4f607ded32d9f7a4349",
        "tokenizer_2/merges.txt": "9fd691f7c8039210e0fced15865466c65820d09b63988b0174bfe25de299051a",
        "tokenizer_2/special_tokens_map.json": "c2d0fb8b86ad86b1f46134d4a5f93fd1e688c932a78efc8d149087c33a53ad06",
        "tokenizer_2/tokenizer_config.json": "a7cda9f488d12f08f294d50f65472feb1d74b2e31be386a79ec621d0212f86d9",
        "tokenizer_2/vocab.json": "e089ad92ba36837a0d31433e555c8f45fe601ab5c221d4f607ded32d9f7a4349",
        "trans_vae/config.json": "4dcb702898f532ecd92be3f9a6b592dd3da25331fbcc7257e3064feb9ef22b8d",
        "trans_vae/diffusion_pytorch_model.safetensors": "925ffed4df7b2f57dbb549ac1ef374a26a1ead8d247eaf054dab641f82a8e0b7",
        "unet/config.json": "4eb52473870c393883bf38967b9f3c4cf0883ab86f43458e19e7d0152c6a2e1e",
        "unet/diffusion_pytorch_model.safetensors": "05b5cd5ee2cbd7cd9c23008b7f76918cfc8e75aa0c45e7ce4cd1c741629b8f1d",
        "vae/config.json": "0084b76f6221d3aa992053b06249fa932bdc55b2fb1b5590560e02bda2f7821c",
        "vae/diffusion_pytorch_model.safetensors": "ce4b137acad050c9072769cfb02fdc6ecb8dc0957586db5f6fab71d18103ccc1",
    },
    "marigold": {
        ".gitattributes": "11ad7efa24975ee4b0c3c3a38ed18737f0658a5f75a0a96787b576a78a023361",
        "LICENSE": "14461cde423cb9dd892e8d448fa9b8a8b106329241d35c691db63278c6c28cea",
        "NOTICE": "b6e37754c3561b8920412f393409787ef851ac53b7b8143265e32323c4de72b8",
        "README.md": "90ee5bc09a540980072d4b00fb93e98563b6cb0e70edf6756ead91e0d63560d6",
        "model_index.json": "4afb86d401903499497af0d0d9202ecc341b321b23a42e42867e8cc50c1df4cf",
        "scheduler/scheduler_config.json": "5cc63ea04344def32977bf0a049a1c4b4f1453f63ce4913afca103c717cc4b5c",
        "text_encoder/config.json": "21b605929e6d88dab311763cc2f0c67aedc05889c143b82614ff681af234d239",
        "text_encoder/model.safetensors": "305b018799a2e1dba83e9db17654309814ff4212e40b8096b237ce2e3794a132",
        "tokenizer/merges.txt": "9fd691f7c8039210e0fced15865466c65820d09b63988b0174bfe25de299051a",
        "tokenizer/special_tokens_map.json": "f118ab3a983206e4f32583448de6bd6aae4ee21869135cef1f5848a753cdaab6",
        "tokenizer/tokenizer_config.json": "cb591546bf1d3135b59adc6da78326e03a3d6b067c26cb81960fef8ef491708f",
        "tokenizer/vocab.json": "e089ad92ba36837a0d31433e555c8f45fe601ab5c221d4f607ded32d9f7a4349",
        "unet/config.json": "0c892bfa328adef668e93abc931ba10449429c8d20e0500d28164c3ef648ff29",
        "unet/diffusion_pytorch_model.safetensors": "baf19abcc3b59af0e9a32b19781bf062aa99ced5d6f7d661902b59b0b4e1fb29",
        "vae/config.json": "c96018ba17135cf0d34ddc3b73653f75393a3a0406bdc363234cda5b40ae3296",
        "vae/diffusion_pytorch_model.safetensors": "8d0c34f57abe50f323040f2366c8e22b941068dcdf53c8eb1d6fafb838afecb7",
    },
}
DEFAULT_DIR = alive.PRIVATE_DIR / "seethrough"   # code/, layerdiff3d/, marigold/
CREDIT = ("See-through by Jian Lin, Chengze Li et al. (shitagaki-lab, SIGGRAPH 2026): code Apache-2.0; "
          "LayerDiff3D and Marigold weights CreativeML OpenRAIL++-M "
          "(https://github.com/shitagaki-lab/see-through)")
DEFAULT_RESOLUTION = 1280
DEFAULT_STEPS = 30
DEFAULT_DEPTH_RESOLUTION = 768
DEFAULT_SEED = 42
# Untracked files with these endings in the checkout could be imported in place of real modules.
# (.pyc files are left alone: Python writes them itself, under __pycache__, next to tracked sources.)
IMPORTABLE_SUFFIXES = (".py", ".pyi", ".pyd", ".so", ".pth")


# ---------------------------------------------------------------- pins

def _git(code_dir: Path, *args: str) -> str:
    return subprocess.run(["git", "-C", str(code_dir), *args], capture_output=True, text=True,
                          check=True).stdout.strip()


def check_code(code_dir: Path) -> list[str]:
    """The checkout must be the pinned commit with no tracked file changed and no
    untracked file Python could import: load_backend puts code/common first on
    sys.path, where a stray common/cv2.py would run in place of the real package.
    Other untracked files (outputs, caches) are fine."""
    if not (Path(code_dir) / ".git").exists():
        return [f"no See-through checkout at {code_dir}"]
    try:
        head = _git(code_dir, "rev-parse", "HEAD")
        dirty = _git(code_dir, "status", "--porcelain", "--untracked-files=no")
        # --others without an exclude lists ignored files too: an ignored module still imports.
        stray = [f for f in _git(code_dir, "ls-files", "--others").splitlines()
                 if f.endswith(IMPORTABLE_SUFFIXES)]
    except (subprocess.CalledProcessError, FileNotFoundError) as e:
        return [f"cannot read the checkout at {code_dir}: {e}"]
    problems = []
    if head != SEETHROUGH_COMMIT:
        problems.append(f"checkout is at {head[:12]}, pinned {SEETHROUGH_COMMIT[:12]}")
    if dirty:
        problems.append("tracked files in the checkout are changed: " + dirty.replace("\n", "; "))
    if stray:
        problems.append("untracked code in the checkout (Python could import it): " + "; ".join(stray[:10]))
    return problems


def verify_weights(weights_dir: Path) -> list[str]:
    problems = []
    for name, pins in WEIGHT_SHA256.items():
        problems += [f"{name}: {p}" for p in alive.verify_files(Path(weights_dir) / name, pins)]
    return problems


def fetch(base: Path) -> list[str]:
    """Clone the pinned commit and download the pinned weight files, then verify."""
    code = base / "code"
    if not (code / ".git").exists():
        code.mkdir(parents=True, exist_ok=True)
        for args in (["init", "-q"], ["remote", "add", "origin", SEETHROUGH_GIT],
                     ["fetch", "-q", "--depth", "1", "origin", SEETHROUGH_COMMIT],
                     ["checkout", "-q", "FETCH_HEAD"]):
            subprocess.run(["git", "-C", str(code), *args], check=True)
    from huggingface_hub import snapshot_download
    for name, (repo, rev) in MODELS.items():
        snapshot_download(repo, revision=rev, local_dir=str(base / name),
                          allow_patterns=list(WEIGHT_SHA256[name]))
    return check_code(code) + verify_weights(base)


def device_report(device: str) -> dict:
    import torch
    if device == "auto":
        device = "cuda" if torch.cuda.is_available() else "cpu"
    out = {"device": device}
    if device == "cuda" and torch.cuda.is_available():
        props = torch.cuda.get_device_properties(0)
        out.update(gpu=props.name, vram_gb=round(props.total_memory / 2**30, 1))
    return out


# ---------------------------------------------------------------- run

def offload(pipeline, device: str, group_offload: bool):
    """What See-through's own loaders do after moving a pipeline to the GPU
    (common/utils/inference_utils.py at the pinned commit): diffusers group
    offload, one block per group. Those loaders are skipped here (the pipeline is
    preset), so their `group_offload` argument does nothing: this is where it
    happens."""
    if group_offload:
        pipeline.enable_group_offload(device, num_blocks_per_group=1)
    return pipeline


def load_backend(code_dir: Path, weights_dir: Path, device: str, dtype_name: str = "bfloat16",
                 group_offload: bool = False):
    """See-through's own inference_utils with its two pipelines loaded HERE, from
    the verified local folders, on `device`. Its loaders would fetch by repo name
    and put everything on 'cuda'; they skip loading when the module-level
    pipeline is already set, so we set it, and apply group offload ourselves."""
    import torch
    sys.path.insert(0, str(Path(code_dir) / "common"))
    from utils import inference_utils as iu
    from modules.layerdiffuse.diffusers_kdiffusion_sdxl import KDiffusionStableDiffusionXLPipeline
    from modules.layerdiffuse.vae import TransparentVAE
    from modules.layerdiffuse.layerdiff3d import UNetFrameConditionModel
    from modules.marigold import MarigoldDepthPipeline
    dt = getattr(torch, dtype_name)

    def layerdiff():
        ld = Path(weights_dir) / "layerdiff3d"
        p = KDiffusionStableDiffusionXLPipeline.from_pretrained(
            ld, trans_vae=TransparentVAE.from_pretrained(ld, subfolder="trans_vae"),
            unet=UNetFrameConditionModel.from_pretrained(ld, subfolder="unet"), scheduler=None)
        for m in (p.vae, p.trans_vae, p.unet, p.text_encoder, p.text_encoder_2):
            m.to(dtype=dt, device=device)
        return offload(p, device, group_offload)

    def marigold():
        mg = Path(weights_dir) / "marigold"
        p = MarigoldDepthPipeline.from_pretrained(
            mg, unet=UNetFrameConditionModel.from_pretrained(mg, subfolder="unet"))
        p.to(device=device, dtype=dt)
        return offload(p, device, group_offload)

    return iu, layerdiff, marigold


def run_pipeline(iu, make_layerdiff, make_marigold, image: Path, save_dir: Path, *, seed: int,
                 resolution: int, steps: int, depth_resolution: int) -> dict:
    """See-through's main pipeline (inference/scripts/inference_psd.py at the pinned
    commit), one model in memory at a time. Returns seconds per stage. Group
    offload is the makers' job (load_backend): See-through's apply_* functions
    only act on their group_offload argument when they load the pipeline themselves."""
    import gc
    timing = {}
    for stage, make, call in (
            ("layerdiff", make_layerdiff, lambda: iu.apply_layerdiff(
                str(image), "", save_dir=str(save_dir), seed=seed, resolution=resolution,
                num_inference_steps=steps)),
            ("marigold", make_marigold, lambda: iu.apply_marigold(
                str(image), "", save_dir=str(save_dir), seed=seed, resolution=depth_resolution))):
        t0, c0 = time.monotonic(), time.process_time()
        setattr(iu, f"{stage}_pipeline", make())
        call()
        timing[stage] = {"wall_s": round(time.monotonic() - t0, 1), "cpu_s": round(time.process_time() - c0, 1)}
        setattr(iu, f"{stage}_pipeline", None)
        gc.collect()
    t0 = time.monotonic()
    iu.further_extr(str(save_dir / image.stem), rotate=False, save_to_psd=True, tblr_split=False)
    timing["psd"] = {"wall_s": round(time.monotonic() - t0, 1)}
    return timing


def summarize(folder: Path) -> dict:
    """What came out: the PSD(s) and every layer PNG with its alpha bounding box."""
    import numpy as np
    layers = []
    for p in sorted(folder.glob("*.png")):
        a = alive.load_rgba(p)[:, :, 3]
        ys, xs = np.nonzero(a > 15)
        if len(xs):
            layers.append({"file": p.name, "x": int(xs.min()), "y": int(ys.min()),
                           "width": int(xs.max() - xs.min() + 1), "height": int(ys.max() - ys.min() + 1)})
    return {"psd": sorted(p.name for p in folder.parent.glob(folder.name + "*.psd"))
            + sorted(p.name for p in folder.glob("*.psd")), "layers": layers}


# ---------------------------------------------------------------- CLI

def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--image", type=Path, help="the portrait (RGBA or RGB)")
    p.add_argument("--dir", type=Path, default=DEFAULT_DIR, help="code/ and weights (git-ignored)")
    p.add_argument("--out", type=Path, default=alive.OUT_DIR / "alive" / "seethrough")
    p.add_argument("--fetch", action="store_true", help="clone the pinned code, download the pinned weights")
    p.add_argument("--check", action="store_true", help="report readiness (code, weights, GPU) and exit")
    p.add_argument("--device", default="auto")
    p.add_argument("--allow-cpu", action="store_true", help="run without a GPU (not measured: slow)")
    p.add_argument("--resolution", type=int, default=DEFAULT_RESOLUTION)
    p.add_argument("--steps", type=int, default=DEFAULT_STEPS)
    p.add_argument("--depth-resolution", type=int, default=DEFAULT_DEPTH_RESOLUTION)
    p.add_argument("--seed", type=int, default=DEFAULT_SEED)
    p.add_argument("--group-offload", action="store_true", help="diffusers group offload on both pipelines, for smaller GPUs "
                        "(slower; VRAM not measured here, the authors give about 10 GB instead of 12-16)")
    p.add_argument("--dry-run", action="store_true")
    return p


def main(argv: list[str] | None = None, backend=None) -> int:
    args = build_parser().parse_args(argv)
    inputs = [args.image] if args.image else []
    problems = alive.check_paths(inputs, [args.out, args.dir])
    if not (args.fetch or args.check or args.image):
        problems.append("pass --image, --fetch or --check")
    if args.image and not args.image.is_file():
        problems.append(f"image not found: {args.image}")
    if args.resolution < 256 or args.resolution % 64:
        problems.append("--resolution must be a multiple of 64 and at least 256")
    if args.steps < 1:
        problems.append("--steps must be at least 1")
    if problems:
        for msg in problems:
            print(f"error: {msg}", file=sys.stderr)
        return 2
    plan = {"image": str(args.image) if args.image else None, "out": str(args.out),
            "code": f"{SEETHROUGH_GIT}@{SEETHROUGH_COMMIT}",
            "weights": {k: f"{r}@{v}" for k, (r, v) in MODELS.items()},
            "resolution": args.resolution, "steps": args.steps,
            "depth_resolution": args.depth_resolution, "seed": args.seed,
            "group_offload": args.group_offload}
    if args.dry_run:
        print(json.dumps(plan, indent=2))
        return 0
    if args.fetch:
        problems = fetch(args.dir)
        if problems or not (args.check or args.image):
            for msg in problems:
                print(f"error: {msg}", file=sys.stderr)
            print(json.dumps({"fetched": not problems}))
            return 1 if problems else 0
    if backend is None:
        problems = check_code(args.dir / "code") + verify_weights(args.dir)
        dev = device_report(args.device) if not problems or args.check else {"device": args.device}
        if dev["device"] == "cpu" and not args.allow_cpu:
            problems.append("no CUDA GPU: See-through's authors give 10-16 GB VRAM (pass --allow-cpu to try anyway)")
        if args.group_offload and dev["device"] == "cpu":
            problems.append("--group-offload moves blocks between the GPU and RAM: it needs a GPU device")
        if args.check:
            print(json.dumps({"ready": not problems, **dev, "problems": problems}, indent=2))
            return 0 if not problems else 1
        if problems:
            for msg in problems:
                print(f"error: {msg} (python art/seethrough.py --fetch)", file=sys.stderr)
            return 2
        iu, make_ld, make_mg = load_backend(args.dir / "code", args.dir, dev["device"],
                                            group_offload=args.group_offload)
    else:
        dev = {"device": "test"}
        iu, make_ld, make_mg = backend(args)
    args.out.mkdir(parents=True, exist_ok=True)
    timing = run_pipeline(iu, make_ld, make_mg, args.image, args.out, seed=args.seed,
                          resolution=args.resolution, steps=args.steps,
                          depth_resolution=args.depth_resolution)
    report = {"plan": plan, **dev, "timing": timing, "credits": [CREDIT],
              **summarize(args.out / args.image.stem)}
    (args.out / args.image.stem / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
