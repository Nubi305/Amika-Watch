"""amika-studio voice|lines|lipsync|motion|all (docs/STUDIO.md).

Each job checks the computer (an NVIDIA GPU and its free VRAM through nvidia-smi, or an Apple Silicon Mac and its
memory) and free disk before it starts, resumes after an interruption (a rerun skips finished steps whose files are
intact), and prints time estimates measured on this computer. `--dry-run` runs every
job end to end with the fake or tiny stand-ins (no model download, no GPU): what CI runs.
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path
from typing import Optional, Sequence

from . import lines, lipsync, motion, preflight, voice
from .common import DEFAULT_OUT, Out, StudioError
from .download import fetch, missing_bytes
from .pins import GENIE_DATA, WAN22_TI2V_5B

GIB = 1024 ** 3
WAN_REFERENCE = ("Wan's own table: a 5 s 720P clip with TI2V-5B takes about 525 s on an RTX 4090 (22.8 GB peak "
                 "VRAM, with offloading)")
# Free VRAM asked for on an NVIDIA card. Wan's table: 22.8 GB peak at 1280x704 on a 24 GB card. With the whole model on
# the GPU (--no-offload) the job asks for 22 GiB; with model CPU offload (the default, at 704x704) for 20 GiB, which a
# 24 GB card still has with a desktop running. Neither figure is measured by this project.
WAN_VRAM_GIB = 22.0
WAN_VRAM_OFFLOAD_GIB = 20.0
# Memory asked for on an Apple Silicon Mac (MLX): the published TI2V-5B runs were on 64 GiB and 128 GiB Macs; one model
# card says "32 GB+ recommended" without a measurement. Not measured by this project (docs/STUDIO.md).
WAN_MAC_MEMORY_GIB = 64.0
MLX_REFERENCE = ("a model card's figure for an 8-bit TI2V-5B with MLX on a 64 GB Mac: 1280x704, 41 frames, 20 steps "
                 "in about 15 min")
VOICE_SERVER = "http://127.0.0.1:8002"


def _parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(prog="amika-studio", description=__doc__.splitlines()[0])
    p.add_argument("--out", type=Path, default=DEFAULT_OUT, help=f"output folder (default {DEFAULT_OUT}); keep it "
                   "outside the repository: everything in it is private")
    p.add_argument("--dry-run", action="store_true", help="check and run with fake/tiny stand-ins: no download, no GPU")
    p.add_argument("--force-vram", "--force-memory", dest="force_vram", action="store_true",
                   help="start even when free VRAM (NVIDIA) or the Mac's memory is below the job's need")
    sub = p.add_subparsers(dest="job", required=True)

    def voice_args(s: argparse.ArgumentParser) -> None:
        s.add_argument("--openamika", type=Path, help="the folder OpenAmika is installed in")
        s.add_argument("--character", default="MekaHime_Amika")
        s.add_argument("--allow-unpinned-voice", action="store_true",
                       help="convert weights OpenAmika's manifest does not list (they are unpickled: trust them first)")
        s.add_argument("--voice-python", help="python of the voice venv (genie-tts, torch); default: studio/.venv-voice when it "
                                                "exists, else this python")
        s.add_argument("--compare-gpu-voice", nargs="?", const=VOICE_SERVER, default=None, metavar="URL",
                       help=f"also measure her GPU voice server (default {VOICE_SERVER}) for comparison")

    def lipsync_args(s: argparse.ArgumentParser) -> None:
        s.add_argument("--source", default=f"server:{VOICE_SERVER}",
                       help="where her vowels come from: server[:URL] (her voice server), fallback[:DIR] (the CPU "
                            "voice `amika-studio voice` made, default <out>/voice), files:DIR (a.wav i.wav ...), "
                            "synthetic (the stand-in)")
        s.add_argument("--name", default="amika")

    def motion_args(s: argparse.ArgumentParser) -> None:
        s.add_argument("--alive", type=Path, help="the alive art folder (art/out/alive/<method>): its phone base is the rest pose")
        s.add_argument("--look", type=Path, help="or an image of the look (then give --face-box)")
        s.add_argument("--face-box", help="x,y,w,h of the face in the 1024 px canvas")
        s.add_argument("--clips", default=",".join(motion.CLIP_IDS), help="comma-separated clip ids")
        s.add_argument("--targets", default=",".join(motion.TARGETS), help="comma-separated targets")
        s.add_argument("--seed", type=int, default=1234)
        s.add_argument("--steps", type=int, default=40, help="sampling steps")
        s.add_argument("--size", type=int, default=704, help="generation size (square, a multiple of 32)")
        s.add_argument("--watch-budget", type=int, default=motion.WATCH_BUDGET,
                       help=f"bytes for all clips of one Watch target (default {motion.WATCH_BUDGET}, spec 4.5)")
        s.add_argument("--no-offload", action="store_true", help="NVIDIA: keep the whole model on the GPU (faster, more VRAM)")
        s.add_argument("--backend", choices=("auto", "wan22", "mlx"), default="auto",
                       help="auto: wan22 (diffusers, CUDA) on an NVIDIA GPU, mlx (mlx-gen) on an Apple Silicon Mac")
        s.add_argument("--mlx-quantize", type=int, choices=(0, 4, 5, 6, 8), default=8,
                       help="mlx: quantize the model's weights to this many bits when loading (0: keep bf16; default 8)")
        s.add_argument("--low-ram", action="store_true", help="mlx: mlx-gen's low-RAM mode (slower, less memory)")

    voice_args(sub.add_parser("voice", help="her voice as ONNX on the CPU (Genie-TTS), the Bridge's fallback"))
    lipsync_args(sub.add_parser("lipsync", help="the uLipSync vowel profile from her voice"))
    ln = sub.add_parser("lines", help="fixed lines made ahead of time in her own voice (acknowledgments, the hourly time lines; D-69)")
    ln.add_argument("--lines", type=Path, help="a text file with more lines, one per row (greetings, the wind-down)")
    ln.add_argument("--no-built-in", action="store_true",
                    help="skip the built-in lines (her four acknowledgments and the hourly time lines)")
    ln.add_argument("--language", default="English", choices=lines.LANGUAGES, help="the language of the lines")
    ln.add_argument("--voice-python", help="python of the voice venv; default: studio/.venv-voice when it exists")
    s = sub.add_parser("motion", help="the motion library (Wan 2.2 TI2V-5B) and its manifests")
    motion_args(s)
    s.add_argument("--list", action="store_true", help="list the clips and exit")
    a = sub.add_parser("all", help="voice, then lipsync, then motion")
    voice_args(a)
    lipsync_args(a)
    motion_args(a)
    return p


def _check(needs: preflight.Needs, args, out: Out, run_cmd=preflight.run_command, free_of=preflight.disk_free,
           system=None) -> None:
    rep = preflight.check(needs, run=run_cmd, free_of=free_of, dry_run=args.dry_run, force_vram=args.force_vram,
                          system=system)
    out.say(f"== {needs.job} ==")
    for line in rep.lines():
        out.say(line)


def _out_dir(args) -> Path:
    base = Path(args.out).expanduser()
    return base / "dry-run" if args.dry_run else base


def job_voice(args, out: Out, *, worker_cmd: Optional[list[str]] = None, **pf) -> dict:
    out_dir = _out_dir(args)
    folder = out_dir / "voice"
    need = 0 if args.dry_run else missing_bytes(GENIE_DATA, folder) + 2 * GIB  # resource pack + ONNX (~0.3 GB) + headroom
    _check(preflight.Needs("voice", 0.0, {folder: need}), args, out, **pf)
    cmd = worker_cmd or voice.default_worker_cmd(args.voice_python)
    if not args.dry_run and worker_cmd is None:
        out.say(f"Genie runs with: {cmd[0]}")
    gpu = lipsync.voice_server_voice(args.compare_gpu_voice, args.character) if args.compare_gpu_voice else None
    openamika, allow = args.openamika, args.allow_unpinned_voice
    if args.dry_run and openamika is None:
        openamika, allow = _dry_openamika(out_dir), True
        out.say("dry run: tiny stand-in voice files (not a voice), nothing converted")
    return voice.run(out_dir, out, openamika_dir=openamika, character=args.character, worker_cmd=cmd,
                     allow_unpinned=allow, gpu_voice=gpu, dry_run=args.dry_run)


def job_lines(args, out: Out, *, worker_cmd: Optional[list[str]] = None, **hooks) -> dict:
    out.say("== lines ==")
    texts = ([] if args.no_built_in else lines.built_in_lines()) + (lines.read_lines_file(args.lines) if args.lines else [])
    if not texts:
        raise StudioError("no lines to make: --no-built-in was given without --lines FILE")
    return lines.run(_out_dir(args), out, texts=texts, language=args.language,
                     worker_cmd=worker_cmd or voice.default_worker_cmd(args.voice_python),
                     force_memory=args.force_vram, dry_run=args.dry_run, **hooks)


def _dry_openamika(out_dir: Path) -> Path:
    """OpenAmika's speaker layout with placeholder bytes, so a dry run walks every step without her files."""
    import json

    from .lipsync import synthetic_voice, wav_from_pcm

    root = out_dir / "stand-in-openamika"
    folder = root / "vendor" / "tts-engine" / "Speakers" / "MekaHime_Amika"
    (folder / "references").mkdir(parents=True, exist_ok=True)
    (folder / "character.json").write_text(json.dumps({"character_id": "MekaHime_Amika", "language": "Japanese"}))
    (folder / "MekaHime_Amika.ckpt").write_bytes(b"stand-in ckpt")
    (folder / "MekaHime_Amika.pth").write_bytes(b"stand-in pth")
    (folder / "references" / "neutral.wav").write_bytes(wav_from_pcm(synthetic_voice()("ああああああ。")))
    (folder / "references" / "emotions.json").write_text(
        json.dumps({"neutral1": {"audio": "neutral.wav", "text": "ああああああ。"}}, ensure_ascii=False))
    return root


def job_lipsync(args, out: Out, **pf) -> dict:
    out_dir = _out_dir(args)
    _check(preflight.Needs("lipsync", 0.0, {out_dir / "lipsync": 50 * 1024 * 1024}), args, out, **pf)
    src = "synthetic" if args.dry_run else args.source
    lines = None
    if src == "synthetic":
        speak = lipsync.synthetic_voice()
    elif src.startswith("files:"):
        speak, found = lipsync.files_voice(Path(src[len("files:"):]).expanduser())
        lines = found
    elif src.startswith("fallback"):
        folder = Path(src.split(":", 1)[1]).expanduser() if ":" in src else out_dir / "voice"
        speak = lipsync.fallback_voice(folder, voice.default_worker_cmd(getattr(args, "voice_python", None)))
        src = "fallback"
    elif src.startswith("server"):
        url = src.split(":", 1)[1] if ":" in src else VOICE_SERVER
        speak = lipsync.voice_server_voice(url, getattr(args, "character", "MekaHime_Amika"))
        src = "server"
    else:
        raise StudioError(f"Unknown --source {src!r}: use server[:URL], fallback[:DIR], files:DIR or synthetic.")
    out.say(f"Calibrating from: {src.split(':')[0]}")
    try:
        res = lipsync.run(out_dir, speak, out, name=args.name, lines=lines, source=src.split(":")[0])
    finally:
        getattr(speak, "close", lambda: None)()
    return res.report


def _face_box(text: Optional[str]):
    if not text:
        return None
    try:
        box = [int(v) for v in text.split(",")]
    except ValueError:
        box = []
    if len(box) != 4:
        raise StudioError("--face-box is x,y,w,h in whole pixels of the 1024 px canvas.")
    return box


def job_motion(args, out: Out, *, encoder=None, fetcher=fetch, mlx_runner=None, **pf) -> dict:
    out_dir = _out_dir(args)
    if getattr(args, "list", False):
        out.say(motion.describe_clips())
        return {}
    clips = [c.strip() for c in args.clips.split(",") if c.strip()]
    targets = [t.strip() for t in args.targets.split(",") if t.strip()]
    model_dir = motion.model_folder(Path(args.out).expanduser())
    if args.dry_run:
        _check(preflight.Needs("motion", 0.0, {out_dir / "motion": 1 * GIB}), args, out, **pf)
        backend = motion.FakeBackend()
        look = motion.load_look(alive_dir=args.alive, look=args.look, face_box=_face_box(args.face_box), size=256) \
            if (args.alive or args.look) else _dry_look()
        out.say("dry run: the fake backend stands in for Wan 2.2 (nothing downloaded)")
        reference = None
    else:
        kind = args.backend
        if kind == "auto":
            found = preflight.accelerator(pf.get("run_cmd", preflight.run_command), pf.get("system"))
            kind = "mlx" if found == "apple" else "wan22"
        need = missing_bytes(WAN22_TI2V_5B, model_dir) + 3 * GIB  # the model + frames and clips
        vram = WAN_VRAM_GIB if args.no_offload else WAN_VRAM_OFFLOAD_GIB
        mac_memory = WAN_MAC_MEMORY_GIB if kind == "mlx" or args.backend == "auto" else 0.0
        _check(preflight.Needs("motion", vram, {model_dir: need}, mac_memory_gib=mac_memory),
               args, out, **pf)
        look = motion.load_look(alive_dir=args.alive, look=args.look, face_box=_face_box(args.face_box))
        out.say(f"Model: {WAN22_TI2V_5B.repo} @ {WAN22_TI2V_5B.revision[:10]} ({WAN22_TI2V_5B.license}, "
                f"{WAN22_TI2V_5B.total_bytes / 1e9:.1f} GB)")
        fetcher(WAN22_TI2V_5B, model_dir, out)
        if kind == "mlx":
            backend = motion.MlxGenBackend(model_dir, out_dir / "motion" / "mlx", width=args.size, height=args.size,
                                           steps=args.steps, quantize=args.mlx_quantize, low_ram=args.low_ram,
                                           runner=mlx_runner)
            reference = MLX_REFERENCE
            out.say("Backend: mlx-gen (MLX, Apple Silicon). Not run by this project on any Mac: the first clip measures it.")
        else:
            backend = motion.Wan22Backend(model_dir, width=args.size, height=args.size, steps=args.steps,
                                          offload=not args.no_offload)
            reference = WAN_REFERENCE
    res = motion.run(out_dir, out, look, backend=backend, clips=clips, targets=targets, seed=args.seed,
                     encoder=encoder, watch_budget=args.watch_budget, reference=reference)
    return res.report


def _dry_look() -> motion.Look:
    """A drawn stand-in (shapes, not a person) when a dry run is given no look."""
    from PIL import Image, ImageDraw

    s = 256
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([s * .3, s * .12, s * .7, s * .52], fill=(250, 220, 200, 255))
    for x in (.38, .54):
        d.ellipse([s * x, s * .25, s * (x + .08), s * .32], fill=(60, 40, 120, 255))
    d.arc([s * .44, s * .36, s * .56, s * .44], 20, 160, fill=(180, 60, 80, 255), width=3)
    d.rectangle([s * .35, s * .52, s * .65, s * .95], fill=(80, 120, 200, 255))
    import numpy as np

    return motion.Look(np.asarray(im).copy(), (int(s * .3), int(s * .12), int(s * .4), int(s * .4)), "dry-run-shapes")


def main(argv: Optional[Sequence[str]] = None, out: Optional[Out] = None, **hooks) -> int:
    args = _parser().parse_args(argv)
    out = out or Out()
    out_dir = _out_dir(args)
    try:
        _inside_repo_guard(out_dir)
        if args.job in ("voice", "all"):
            job_voice(args, out, **{k: v for k, v in hooks.items() if k in ("worker_cmd", "run_cmd", "free_of", "system")})
        if args.job == "lines":
            job_lines(args, out, **{k: v for k, v in hooks.items()
                                    if k in ("worker_cmd", "memory", "pressure", "talking", "sleep", "quiet_s", "wait_talk_s")})
        if args.job in ("lipsync", "all"):
            job_lipsync(args, out, **{k: v for k, v in hooks.items() if k in ("run_cmd", "free_of", "system")})
        if args.job in ("motion", "all"):
            job_motion(args, out, **{k: v for k, v in hooks.items()
                                     if k in ("encoder", "run_cmd", "free_of", "system", "fetcher", "mlx_runner")})
    except StudioError as exc:
        out.say(f"amika-studio: {exc}")
        return 2
    except KeyboardInterrupt:
        out.say("Interrupted. Run the same command again to resume: finished steps are kept.")
        return 130
    out.say(f"Outputs: {out_dir}")
    return 0


def _inside_repo_guard(out_dir: Path) -> None:
    """D-009: her look and voice never land where git could pick them up."""
    repo = Path(__file__).resolve().parents[2]
    try:
        Path(out_dir).expanduser().resolve().relative_to(repo)
    except ValueError:
        return
    raise StudioError(f"--out {out_dir} is inside the repository ({repo}); choose a folder outside it (default "
                      f"{DEFAULT_OUT}) so nothing private can be committed.")


if __name__ == "__main__":
    sys.exit(main())
