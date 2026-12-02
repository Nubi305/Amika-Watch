"""Amika Studio: the fixes from docs/reviews/v15-studio.md and the Apple Silicon Mac path (D-52). Stand-ins only:
drawn shapes, the fake Genie worker, a fake mlx-gen; no model, no network, never her look or voice."""
from __future__ import annotations

import io
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

import numpy as np
import pytest
from PIL import Image

from bridge import fallback_voice as bridge_fallback
from fakes.genie import fake_python
from studio import cli, common, lipsync, motion, preflight, voice
from studio.common import Out, StudioError
from test_studio_motion import ENCODER, FFMPEG, standin
from test_studio_voice import fake_fetch, openamika, tiny_data

STUDIO = Path(common.__file__).resolve().parent
BRIDGE = STUDIO.parent
GIB = 1024 ** 3
MAC = ("Darwin", "arm64")
INTEL_MAC = ("Darwin", "x86_64")  # the user's Mac (D-61)


def sysctl(memory_gib: float, chip: str = "Apple M3 Pro"):
    def run(argv):
        if argv[0] == "nvidia-smi":
            raise FileNotFoundError("nvidia-smi")
        if argv[:2] == ["sysctl", "-n"]:
            return {"hw.memsize": f"{int(memory_gib * GIB)}\n", "machdep.cpu.brand_string": chip + "\n"}[argv[2]]
        raise FileNotFoundError(argv[0])

    return run


def requirement_lines(path: Path) -> list[str]:
    """Logical requirement lines: comments dropped, backslash continuations joined."""
    text = re.sub(r"\\\n", " ", path.read_text())
    return [line.strip() for line in text.splitlines() if line.strip() and not line.strip().startswith("#")]


# ------------------------------------------------------------------------------------------------ B1
@pytest.mark.parametrize("name", sorted(p.name for p in STUDIO.glob("requirements-*.txt")))
def test_a_requirements_file_hashes_every_line_or_none(name):
    """One --hash switches pip to --require-hashes for the whole file: the documented install then fails on the
    first line without one (review B1)."""
    lines = requirement_lines(STUDIO / name)
    assert lines, name
    hashed = [line for line in lines if "--hash" in line]
    assert len(hashed) in (0, len(lines)), f"{name} mixes hashed and unhashed lines: pip refuses it"
    for line in lines:
        assert re.match(r"^[A-Za-z0-9_.\-\[\]]+==[0-9][^ ]*( |$)", line), f"{name}: not pinned by version: {line}"


def test_the_studio_requirements_files_exist_and_genie_stays_pinned():
    from studio.pins import GENIE_TTS_VERSION, GENIE_TTS_WHEEL_SHA256

    names = {p.name for p in STUDIO.glob("requirements-*.txt")}
    assert names == {"requirements-voice.txt", "requirements-voice-intel-mac.txt", "requirements-motion.txt",
                     "requirements-motion-mac.txt"}
    intel = requirement_lines(STUDIO / "requirements-voice-intel-mac.txt")
    # D-61: the last torch built for Intel Macs, the numpy it needs, and the same Genie as everywhere else
    assert {"torch==2.2.2", "numpy==1.26.4", f"genie-tts=={GENIE_TTS_VERSION}"} <= set(intel)
    assert f"genie-tts=={GENIE_TTS_VERSION}" in requirement_lines(STUDIO / "requirements-voice.txt")
    assert len(GENIE_TTS_WHEEL_SHA256) == 64
    assert f"mlx-gen=={motion.MLX_GEN_VERSION}" in requirement_lines(STUDIO / "requirements-motion-mac.txt")


def test_both_motion_venvs_can_reach_her_voice_server_at_the_bridges_pins():
    """The launcher runs every job in the motion venv: lipsync's default source needs the Socket.IO client there."""
    bridge = requirement_lines(BRIDGE / "requirements.txt")
    wanted = [line for line in bridge if line.startswith(("python-socketio==", "aiohttp=="))]
    assert len(wanted) == 2
    for name in ("requirements-motion.txt", "requirements-motion-mac.txt"):
        assert set(wanted) <= set(requirement_lines(STUDIO / name)), name


# ------------------------------------------------------------------------------------------------ B2
def test_the_voice_venv_is_found_where_the_docs_say_to_make_it(tmp_path):
    assert common.voice_venv_python(tmp_path) is None
    py = tmp_path / "studio" / ".venv-voice" / "bin" / "python"
    py.parent.mkdir(parents=True)
    py.write_text("")
    assert common.voice_venv_python(tmp_path) == str(py)
    assert bridge_fallback.VOICE_VENV_PYTHONS == common.VOICE_VENV_PYTHONS  # the Bridge looks in the same places


def test_default_python_prefers_the_flag_then_the_voice_venv_then_this_python(monkeypatch):
    monkeypatch.setattr(voice, "voice_venv_python", lambda: "/venv/python")
    assert voice.default_python("/given/python") == "/given/python"
    assert voice.default_worker_cmd() == ["/venv/python", "-m", "studio.genie_worker"]
    monkeypatch.setattr(voice, "voice_venv_python", lambda: None)
    assert voice.default_python() == sys.executable


def test_amika_studio_voice_runs_genie_in_the_voice_venv_without_a_flag(tmp_path, monkeypatch):
    """Review B2: `amika-studio voice --openamika DIR` used this python, which has no genie_tts. The fake python
    stands in for studio/.venv-voice's; the job converts and measures with it."""
    venv_python = str(fake_python(tmp_path / "venv"))
    monkeypatch.setattr(voice, "voice_venv_python", lambda: venv_python)
    monkeypatch.setitem(voice.run.__kwdefaults__, "genie_data", tiny_data())
    monkeypatch.setitem(voice.run.__kwdefaults__, "fetcher", fake_fetch)
    monkeypatch.setattr(cli, "missing_bytes", lambda pin, folder: 0)
    s = io.StringIO()
    rc = cli.main(["--out", str(tmp_path / "out"), "voice", "--openamika", str(openamika(tmp_path)),
                   "--character", "Stand_In", "--allow-unpinned-voice"], out=Out(s),
                  run_cmd=sysctl(16), free_of=lambda p: 100 * GIB, system=MAC)
    text = s.getvalue()
    assert rc == 0, text
    assert f"Genie runs with: {venv_python}" in text
    assert "Mac: Apple M3 Pro, 16 GiB memory" in text  # no GPU is asked for: the voice job runs on the CPU
    assert (tmp_path / "out" / "voice" / "onnx" / "vits_fp32.onnx").is_file()
    assert json.loads((tmp_path / "out" / "voice" / "voice_report.json").read_text())["rtf_mean"] > 0


def test_without_a_voice_venv_the_error_says_how_to_make_one(tmp_path, monkeypatch):
    monkeypatch.setattr(voice, "voice_venv_python", lambda: None)
    monkeypatch.setitem(voice.run.__kwdefaults__, "genie_data", tiny_data())
    monkeypatch.setitem(voice.run.__kwdefaults__, "fetcher", fake_fetch)
    monkeypatch.setattr(cli, "missing_bytes", lambda pin, folder: 0)
    s = io.StringIO()
    rc = cli.main(["--out", str(tmp_path / "out"), "voice", "--openamika", str(openamika(tmp_path)),
                   "--character", "Stand_In", "--allow-unpinned-voice"], out=Out(s),
                  run_cmd=sysctl(16), free_of=lambda p: 100 * GIB, system=MAC)
    text = s.getvalue()
    assert rc == 2 and "Traceback" not in text
    assert "studio/.venv-voice" in text and "requirements-voice.txt" in text and "--voice-python" in text
    assert "requirements-voice-intel-mac.txt" in text and "python3.12" in text


# ------------------------------------------------------------------------------------------------ voice, small
def test_a_hung_genie_worker_is_stopped_after_the_timeout(tmp_path, monkeypatch):
    out_dir = tmp_path / "out"
    cmd = [str(fake_python(tmp_path / "bin")), "-m", "studio.genie_worker"]
    voice.run(out_dir, Out(io.StringIO()), openamika_dir=openamika(tmp_path), character="Stand_In",
              allow_unpinned=True, worker_cmd=cmd, genie_data=tiny_data(), fetcher=fake_fetch)
    monkeypatch.setenv("FAKE_GENIE_HANG", "1")
    client = voice.WorkerClient(cmd, out_dir / "voice" / "voice.json", timeout_s=1.0)
    t0 = time.monotonic()
    with pytest.raises(StudioError, match="did not answer within 1 s"):
        client.ask(cmd="say", text="あ")
    assert time.monotonic() - t0 < 10
    client.close()
    assert client.proc.poll() is not None


def test_a_chinese_voice_is_told_about_the_missing_roberta_model(tmp_path):
    s = io.StringIO()
    voice.run(tmp_path / "out", Out(s), openamika_dir=openamika(tmp_path, language="Chinese"), character="Stand_In",
              allow_unpinned=True, worker_cmd=[str(fake_python(tmp_path / "bin")), "-m", "studio.genie_worker"],
              genie_data=tiny_data(), fetcher=fake_fetch)
    assert "RoBERTa" in s.getvalue()
    s = io.StringIO()
    voice.run(tmp_path / "out2", Out(s), openamika_dir=openamika(tmp_path / "j"), character="Stand_In",
              allow_unpinned=True, worker_cmd=[str(fake_python(tmp_path / "bin")), "-m", "studio.genie_worker"],
              genie_data=tiny_data(), fetcher=fake_fetch)
    assert "RoBERTa" not in s.getvalue()


# ------------------------------------------------------------------------------------------------ lipsync
def test_the_voice_server_is_asked_in_its_own_language_name():
    assert lipsync.SERVER_LANGUAGE == "Japanese"  # docs/OPENAMIKA_API.md: English / Japanese / Chinese, never "ja"
    from bridge.openamika_live import tts_language

    assert tts_language("ああああああ。") in (None, "", lipsync.SERVER_LANGUAGE)


def test_no_socketio_is_a_plain_error_not_a_traceback(tmp_path, monkeypatch):
    monkeypatch.setitem(sys.modules, "socketio", None)  # as in a venv without python-socketio
    s = io.StringIO()
    rc = cli.main(["--out", str(tmp_path), "lipsync", "--source", "server:http://127.0.0.1:9"], out=Out(s),
                  run_cmd=sysctl(16), free_of=lambda p: GIB, system=MAC)
    assert rc == 2 and "python-socketio" in s.getvalue() and "--source fallback" in s.getvalue()


def test_lipsync_can_calibrate_from_the_cpu_voice_the_voice_job_made(tmp_path, monkeypatch):
    """On a Mac with no voice server running: `amika-studio lipsync --source fallback` speaks the vowels with Genie.
    (The fake worker answers a tone, so the profile is meaningless here: this checks the path, not accuracy.)"""
    cmd = [str(fake_python(tmp_path / "bin")), "-m", "studio.genie_worker"]
    voice.run(tmp_path / "out", Out(io.StringIO()), openamika_dir=openamika(tmp_path), character="Stand_In",
              allow_unpinned=True, worker_cmd=cmd, genie_data=tiny_data(), fetcher=fake_fetch)
    speak = lipsync.fallback_voice(tmp_path / "out" / "voice", cmd)
    pcm = speak("ああああああ。")
    assert len(pcm) > 24_000 * 2 * 0.3  # 24 kHz mono PCM16
    assert speak.client.proc.poll() is None
    speak.close()
    with pytest.raises(StudioError, match="amika-studio voice"):
        lipsync.fallback_voice(tmp_path / "nothing", cmd)
    monkeypatch.setattr(voice, "voice_venv_python", lambda: cmd[0])
    made = {}

    def fake_run(out_dir, speak, out, **kw):
        made["pcm"] = speak("いいいいいい。")
        made["source"] = kw["source"]
        return lipsync.LipsyncResult(Path("p"), Path("r"), {})

    monkeypatch.setattr(lipsync, "run", fake_run)
    rc = cli.main(["--out", str(tmp_path / "out"), "lipsync", "--source", "fallback"], out=Out(io.StringIO()),
                  run_cmd=sysctl(16), free_of=lambda p: GIB, system=MAC)
    assert rc == 0 and made["source"] == "fallback" and len(made["pcm"]) > 1000


# ------------------------------------------------------------------------------------------------ preflight on a Mac
def test_an_apple_silicon_mac_is_recognised_with_its_memory():
    mac = preflight.query_mac(sysctl(36), MAC)
    assert mac == preflight.Mac("Apple M3 Pro", 36.0)
    assert preflight.query_mac(sysctl(36), ("Linux", "x86_64")) is None
    intel = preflight.query_mac(sysctl(16, "Intel(R) Core(TM) i7-9750H CPU @ 2.60GHz"), INTEL_MAC)
    assert intel is not None and not intel.apple_silicon and intel.memory_gib == 16.0
    assert preflight.accelerator(sysctl(16), INTEL_MAC) == "none"  # MLX does not run on an Intel Mac
    assert preflight.accelerator(sysctl(36), MAC) == "apple"
    assert preflight.accelerator(sysctl(36), ("Linux", "x86_64")) == "none"
    assert preflight.accelerator(lambda a: "RTX 4090, 24564, 23000, 560\n", MAC) == "nvidia"


def test_a_mac_with_too_little_memory_is_told_plainly_and_can_force(tmp_path):
    needs = preflight.Needs("motion", 20, {tmp_path: GIB}, mac_memory_gib=64)
    with pytest.raises(StudioError) as e:
        preflight.check(needs, run=sysctl(16), free_of=lambda p: 100 * GIB, system=MAC)
    msg = str(e.value)
    assert "64 GiB of memory" in msg and "this Mac has 16 GiB" in msg and "--force-memory" in msg
    assert "not measured" in msg and "NVIDIA" not in msg
    rep = preflight.check(needs, run=sysctl(16), free_of=lambda p: 100 * GIB, system=MAC, force_vram=True)
    assert rep.notes[0].startswith("--force-memory:")
    rep = preflight.check(needs, run=sysctl(64), free_of=lambda p: 100 * GIB, system=MAC)
    assert not rep.notes and rep.lines()[0] == "Mac: Apple M3 Pro, 64 GiB memory (shared with its GPU)"


def test_a_job_that_only_runs_on_nvidia_says_a_mac_has_none(tmp_path):
    with pytest.raises(StudioError, match="which a Mac does not have"):
        preflight.check(preflight.Needs("motion", 20, {tmp_path: GIB}), run=sysctl(128), free_of=lambda p: 100 * GIB,
                        system=MAC)


def test_jobs_without_a_gpu_need_pass_on_any_mac(tmp_path):
    rep = preflight.check(preflight.Needs("voice", 0, {tmp_path: GIB}), run=sysctl(8), free_of=lambda p: 10 * GIB,
                          system=MAC)
    assert not rep.problems and not rep.notes


# ------------------------------------------------------------------------------------------------ motion on a Mac
def write_fake_video(path: Path, frames: np.ndarray) -> None:
    n, h, w, _ = frames.shape
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24",
                    "-s", f"{w}x{h}", "-r", "24", "-i", "-", "-c:v", "libx264", "-crf", "12", "-pix_fmt", "yuv444p",
                    str(path)], input=frames.tobytes(), check=True)


class FakeMlxGen:
    """Stands in for `mlxgen-generate-wan`: checks what it was asked and writes the video the fake backend would."""

    def __init__(self):
        self.calls: list[tuple[list[str], dict]] = []

    def __call__(self, cmd, env):
        self.calls.append((cmd, env))
        opt = {cmd[i]: cmd[i + 1] for i in range(1, len(cmd) - 1) if cmd[i].startswith("--")}
        image = np.asarray(Image.open(opt["--image-path"]).convert("RGB"))
        frames = motion.FakeBackend(size=image.shape[0]).generate(image, motion.CLIPS[4], int(opt["--frames"]),
                                                                   int(opt["--seed"]))
        write_fake_video(Path(opt["--output"]), frames)


needs_ffmpeg = pytest.mark.skipif(not FFMPEG, reason="ffmpeg not installed (the Studio workflow has it)")


@needs_ffmpeg
def test_the_mlx_backend_runs_mlx_gen_offline_against_the_pinned_copy(tmp_path):
    model_dir = tmp_path / "models" / "Wan2.2-TI2V-5B-Diffusers"
    model_dir.mkdir(parents=True)
    fake = FakeMlxGen()
    backend = motion.MlxGenBackend(model_dir, tmp_path / "work", width=96, height=96, steps=7, quantize=8,
                                   low_ram=True, runner=fake, tool="/venv/bin/mlxgen-generate-wan")
    clip = motion.CLIPS[4]
    rest = motion.over(np.asarray(standin(96)), motion.KEY)
    frames = backend.generate(rest, clip, 9, 5)
    assert frames.shape == (9, 96, 96, 3) and frames.dtype == np.uint8
    assert motion.frame_diff(frames[0], rest) < 0.03  # the lossy video still starts on the rest image
    cmd, env = fake.calls[0]
    assert cmd[0] == "/venv/bin/mlxgen-generate-wan"
    opt = {cmd[i]: cmd[i + 1] for i in range(1, len(cmd) - 1) if cmd[i].startswith("--")}
    assert opt["--model"] == "wan2.2-ti2v-5b" and opt["--frames"] == "9" and opt["--fps"] == "24"
    assert opt["--steps"] == "7" and opt["--guidance"] == "5" and opt["--seed"] == "5" and opt["--quantize"] == "8"
    assert opt["--width"] == opt["--height"] == "96" and clip.prompt in opt["--prompt"]
    assert opt["--negative-prompt"] == motion.NEGATIVE and "--low-ram" in cmd
    # only flags read from mlx-gen 0.41.1's Wan parser
    assert {c for c in cmd if c.startswith("--")} <= {
        "--model", "--image-path", "--prompt", "--negative-prompt", "--width", "--height", "--frames", "--fps",
        "--steps", "--guidance", "--seed", "--output", "--quantize", "--low-ram"}
    assert env["HF_HUB_OFFLINE"] == "1"  # never an unpinned download
    from studio.pins import WAN22_TI2V_5B

    snap = Path(env["HF_HUB_CACHE"]) / "models--Wan-AI--Wan2.2-TI2V-5B-Diffusers" / "snapshots" / WAN22_TI2V_5B.revision
    assert snap.resolve() == model_dir.resolve()
    assert not list((tmp_path / "work").iterdir())  # the start image and the raw video are not left behind
    assert backend.settings["mlx_gen"] == motion.MLX_GEN_VERSION


def test_a_missing_mlx_gen_says_how_to_install_it(tmp_path, monkeypatch):
    monkeypatch.setattr(shutil, "which", lambda name: None)
    backend = motion.MlxGenBackend(tmp_path / "m", tmp_path / "w")
    with pytest.raises(StudioError, match="requirements-motion-mac.txt"):
        backend.find_tool()


def test_mlx_gen_failing_is_a_plain_error(tmp_path):
    with pytest.raises(StudioError, match="--low-ram"):
        motion.MlxGenBackend._run([sys.executable, "-c", "import sys; sys.exit(3)"], dict(os.environ))


def mac_motion(tmp_path, memory, *extra, fake=None, system=MAC):
    look = tmp_path / "look.png"
    standin(256).save(look)
    s = io.StringIO()
    fetched = []
    rc = cli.main(["--out", str(tmp_path / "out"), *[e for e in extra if e == "--force-memory"], "motion",
                   "--look", str(look), "--face-box", "77,31,102,102", "--clips", "nod_yes", "--targets", "watch-40,phone",
                   "--size", "96", "--steps", "3", *[e for e in extra if e != "--force-memory"]],
                  out=Out(s), run_cmd=sysctl(memory), free_of=lambda p: 100 * GIB, system=system, encoder=ENCODER,
                  fetcher=lambda pin, folder, out: (fetched.append(pin.repo), Path(folder).mkdir(parents=True, exist_ok=True)),
                  mlx_runner=fake)
    return rc, s.getvalue(), fetched


@needs_ffmpeg
def test_amika_studio_motion_on_a_mac_picks_mlx_and_writes_the_library(tmp_path, monkeypatch):
    monkeypatch.setattr(motion.MlxGenBackend, "find_tool", lambda self: "mlxgen-generate-wan")
    fake = FakeMlxGen()
    rc, text, fetched = mac_motion(tmp_path, 64, fake=fake)
    assert rc == 0, text
    assert "Mac: Apple M3 Pro, 64 GiB memory" in text and "Backend: mlx-gen" in text and "Not run by this project" in text
    assert "Reference only (not measured here)" not in text or "model card" in text
    assert fetched == ["Wan-AI/Wan2.2-TI2V-5B-Diffusers"] and len(fake.calls) == 1
    out = tmp_path / "out" / "motion"
    for target in ("watch-40", "phone"):
        m = json.loads((out / target / "motion_manifest.json").read_text())
        assert motion.validate_manifest(m) == [] and m["model"]["license"] == "Apache-2.0"
    assert json.loads((out / "motion_report.json").read_text())["backend"] == "mlx-gen-wan22-ti2v-5b"
    rc, text, _ = mac_motion(tmp_path, 64, fake=fake)  # a rerun resumes: mlx-gen is not started again
    assert rc == 0 and len(fake.calls) == 1 and "resumed" in text


def test_amika_studio_motion_on_a_small_mac_stops_before_downloading(tmp_path):
    rc, text, fetched = mac_motion(tmp_path, 16)
    assert rc == 2 and fetched == []
    assert "this Mac has 16 GiB" in text and "layered stills" in text


def test_motion_on_an_intel_mac_says_plainly_it_cannot_run_and_downloads_nothing(tmp_path):
    """D-61: the user's Mac is an Intel Mac with 16 GB. No switch forces it: there is nothing to run the model with."""
    for extra in ((), ("--force-memory",), ("--backend", "mlx")):
        rc, text, fetched = mac_motion(tmp_path, 16, *extra, system=INTEL_MAC)
        assert rc == 2 and fetched == [], text
        assert "cannot run on this Mac: it is an Intel Mac" in text and "layered stills" in text
        assert "Apple Silicon Mac with 64 GiB" in text and "NVIDIA" in text and "Traceback" not in text


def test_voice_and_lipsync_preflight_pass_on_an_intel_mac(tmp_path):
    rep = preflight.check(preflight.Needs("voice", 0, {tmp_path: GIB}), run=sysctl(16, "Intel Core i7"),
                          free_of=lambda p: 10 * GIB, system=INTEL_MAC)
    assert not rep.problems and rep.lines()[0] == "Mac: Intel Core i7, 16 GiB memory (an Intel Mac)"
    s = io.StringIO()
    rc = cli.main(["--out", str(tmp_path), "--dry-run", "all", "--clips", "nod_yes", "--targets", "watch-40"],
                  out=Out(s), run_cmd=sysctl(16, "Intel Core i7"), free_of=lambda p: 10 * GIB, system=INTEL_MAC,
                  encoder=ENCODER)
    assert rc == 0, s.getvalue()


def test_the_nvidia_backend_is_refused_on_a_mac(tmp_path):
    rc, text, fetched = mac_motion(tmp_path, 128, "--backend", "wan22")
    assert rc == 2 and fetched == [] and "which a Mac does not have" in text


# ------------------------------------------------------------------------------------------------ motion, small
def test_a_green_look_is_keyed_on_another_colour():
    """Review probe: an opaque region coloured (40,180,90) got alpha 28 with the green key (holes in the clip)."""
    rgba = np.zeros((64, 64, 4), np.uint8)
    rgba[8:56, 8:56] = (40, 180, 90, 255)
    rgba[20:30, 20:30] = (250, 220, 200, 255)
    assert motion.key_alpha(np.array([[[40, 180, 90]]], np.uint8))[0, 0] < 60  # the old behaviour
    key, clearance = motion.choose_key(rgba)
    assert key != motion.KEY and clearance >= motion.KEY_FAR
    shown = motion.over(rgba, key)
    alpha = motion.key_alpha(shown, key)
    assert alpha[8:56, 8:56].min() == 255 and alpha[0, 0] == 0


def test_a_look_clear_of_green_keeps_the_green_key():
    key, clearance = motion.choose_key(np.asarray(standin(128)))
    assert key == motion.KEY and clearance >= motion.KEY_FAR


def test_the_chosen_key_reaches_the_clips_and_the_report(tmp_path):
    rgba = np.zeros((128, 128, 4), np.uint8)
    rgba[16:112, 16:112] = (40, 180, 90, 255)
    rgba[40:80, 40:80] = (250, 220, 200, 255)
    look = motion.Look(rgba, (40, 40, 40, 40), "test")
    s = io.StringIO()
    res = motion.run(tmp_path, Out(s), look, backend=motion.FakeBackend(), clips=["nod_yes"], targets=["phone"],
                     encoder=motion.raw_encoder)
    assert "keying on" in s.getvalue()
    assert tuple(res.report["key_colour"]) != motion.KEY and res.report["key_clearance"] >= motion.KEY_FAR


def test_despill_takes_the_key_out_of_soft_edges_and_blanks_what_is_transparent():
    key = np.array(motion.KEY, np.float32)
    skin = np.array((250, 220, 200), np.float32)
    mixed = np.clip(np.round(0.25 * skin + 0.75 * key), 0, 255).astype(np.uint8)  # an edge pixel, mostly key
    rgb = np.array([[motion.KEY, mixed, skin.astype(np.uint8)]], np.uint8)
    alpha = motion.key_alpha(rgb)
    assert alpha[0, 0] == 0 and 0 < alpha[0, 1] < 255 and alpha[0, 2] == 255
    clean = motion.despill(rgb, alpha, motion.KEY)
    assert clean[0, 0].tolist() == [0, 0, 0]
    assert clean[0, 2].tolist() == [250, 220, 200]
    before = np.abs(rgb[0, 1].astype(np.float32) - skin).sum()
    after = np.abs(clean[0, 1].astype(np.float32) - skin).sum()
    assert after < before  # closer to the look's own colour than the green-tinted pixel was


def test_face_scores_survive_a_face_box_pushed_off_the_canvas():
    """Review probe: 1024 px frames, face box (300,6,400,400), tracked offset (0,-8) raised a broadcast ValueError."""
    rng = np.random.default_rng(1)
    frame = rng.integers(0, 255, (1024, 1024, 3), dtype=np.uint8)
    frames = np.stack([frame, np.roll(frame, -8, axis=0)])
    face = (300, 6, 400, 400)
    scores = motion.face_scores(frames, face, [(0, 0), (0, -8)])
    assert scores[0] == pytest.approx(1.0) and scores[1] > 0.95  # the visible part still matches the rest face
    assert motion.face_scores(frames, face, [(0, 0), (0, -402)])[1] == 0.0  # nothing left to compare


def test_changing_steps_or_size_generates_again(tmp_path):
    """Review: the resume key left out the sampling settings, so a rerun with other values reused old frames."""
    look = motion.Look(np.asarray(standin(128)).copy(), (38, 15, 51, 51), "test")

    class Counting(motion.FakeBackend):
        calls = 0

        def generate(self, *a, **k):
            Counting.calls += 1
            return super().generate(*a, **k)

    def go(backend):
        motion.run(tmp_path, Out(io.StringIO()), look, backend=backend, clips=["nod_yes"], targets=["watch-40"],
                   encoder=motion.raw_encoder)

    go(Counting(size=64))
    go(Counting(size=64))
    assert Counting.calls == 1
    go(Counting(size=96))
    assert Counting.calls == 2
    wan = motion.Wan22Backend(tmp_path, steps=40)
    assert wan.settings == {"width": 704, "height": 704, "steps": 40, "guidance": 5.0}
    assert motion.Wan22Backend(tmp_path, steps=20).settings != wan.settings


def test_an_nvidia_card_is_asked_for_less_with_offload_on():
    assert cli.WAN_VRAM_OFFLOAD_GIB < cli.WAN_VRAM_GIB <= 22.0


# ------------------------------------------------------------------------------------------------ the Bridge's side
def test_the_fallback_voice_settings_are_in_the_env_example_and_readme():
    for name in (".env.example", "README.md"):
        text = (BRIDGE / name).read_text()
        assert "FALLBACK_VOICE_DIR" in text and "FALLBACK_VOICE_PYTHON" in text, name
