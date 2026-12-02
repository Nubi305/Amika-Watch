"""`amika-studio motion`: a motion library from the locked look (D-27), with the amika-motion/1 manifest.

Input: the alive art's iPhone target (`--alive art/out/alive/<method>`, its `phone/manifest.json` + `base.png`), so a
clip's rest pose IS the base the alive runtime draws: the runtime can cut between its stills and a clip without a jump.
The face box (`regions.face`) and the mouth layer come from the same manifest. Or `--look IMAGE --face-box x,y,w,h`.

Per clip (CLIPS), each step resumable (<out>/motion/state.json):
 1. generate: an image-to-video model animates the rest image (over a flat key colour) with the clip's prompt.
    Backends: `wan22` (Wan 2.2 TI2V-5B, Apache-2.0, pinned in pins.py, through diffusers on an NVIDIA GPU), `mlx`
    (the same pinned weights through mlx-gen on an Apple Silicon Mac), `fake` (tests, dry runs);
 2. close the loop: cut where the clip comes back nearest the rest pose, cross-fade the last frames into it, and make
    the first and last frames the rest image exactly; the jump left at the seam is measured (`rest_seam`);
 3. measure: the face is tracked (normalised cross-correlation) and compared with the rest face (SSIM):
    `face_similarity` min/mean. The tracked offset is the `mouth_track` the runtime moves the alive mouth patches by;
 4. encode per target: Watch sizes HEVC (libx265, `hvc1`) opaque over black at 15 fps; iPhone 1024 px H.264 at
    24 fps with packed alpha (colour left half, alpha right half). Then a manifest per target.

Lip-sync over clips: the runtime draws the alive mouth patches (amika-alive/1 `layers.mouth`) offset by `mouth_track`
on clips whose `mouth_overlay` is true; no per-line video model (docs/STUDIO.md says why).
"""
from __future__ import annotations

import json
import math
import os
import shutil
import subprocess
import sys
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable, Optional, Protocol, Sequence

import numpy as np
from PIL import Image

from .common import Out, StudioError, atomic_write_bytes, atomic_write_json, read_json, sha256_file
from .estimate import Estimator
from .pins import WAN22_TI2V_5B
from .state import JobState

SCHEMA = "amika-motion/1"
KEY = (0, 177, 64)  # chroma green behind the rest image while generating; keyed out again for alpha
# When the look itself has colours near the green (hair, eyes, clothes), another key is chosen (choose_key).
KEY_CANDIDATES = (KEY, (255, 0, 255), (0, 71, 187), (0, 255, 255), (255, 255, 0))
KEY_NEAR, KEY_FAR = 40.0, 110.0  # key_alpha's ramp: transparent within NEAR of the key, opaque beyond FAR
PHONE = "phone"
TARGETS = {"watch-40": 240, "watch-41": 260, "watch-42": 276, "watch-44": 272, "watch-45": 294, "watch-46": 308,
           "watch-49": 304, PHONE: 1024}  # art/MANIFEST.md amika-alive/1: square canvases
WATCH_FPS = 15
PHONE_FPS = 24
GEN_FPS = 24  # Wan 2.2 TI2V-5B renders 24 fps
WATCH_BUDGET = 204_800  # spec 4.5 (the user's figure): all clips of one Watch target together; --watch-budget to change
NEGATIVE = ("blurry, distorted face, deformed hands, extra fingers, extra limbs, morphing, flicker, text, watermark, "
            "camera movement, zoom, scene change, background change")


@dataclass(frozen=True)
class Clip:
    id: str
    kind: str  # "loop" (plays while a state lasts) or "gesture" (plays once, then back to rest)
    states: tuple[str, ...]  # PetState raw values it may play in
    seconds: float
    prompt: str
    mouth_overlay: bool = True  # False when the clip's own mouth is the point (a laugh)
    cue: str = ""  # gestures: what triggers it (runtime's choice); "" for loops


STYLE = ("anime girl, same character and outfit, fixed camera, plain background stays the same, gentle natural motion, "
         "she returns to the exact starting pose at the end")
CLIPS: tuple[Clip, ...] = (
    Clip("idle_breath", "loop", ("idle",), 4.0, "breathing slowly, shoulders rise and fall, hair sways softly, blinks once"),
    Clip("greet_wave", "gesture", ("idle",), 3.0, "smiles and waves hello with one hand, then lowers the hand", cue="greeting"),
    Clip("laugh", "gesture", ("happy",), 3.0, "laughs happily with eyes closed, shoulders shaking a little",
         mouth_overlay=False, cue="laugh"),
    Clip("thinking", "loop", ("thinking", "working"), 4.0, "looks up and to the side, thinking, a finger near her chin"),
    Clip("nod_yes", "gesture", (), 2.0, "nods yes twice, smiling", cue="yes"),
    Clip("shake_no", "gesture", (), 2.0, "shakes her head no gently", cue="no"),
    Clip("shy_look_away", "gesture", ("happy",), 3.0, "blushes and looks away shyly, then looks back", cue="shy"),
    Clip("excited_bounce", "gesture", ("happy",), 2.5, "bounces with excitement, bright smile", cue="excited"),
    Clip("sleepy", "loop", ("sleeping",), 4.0, "drowsy, eyes half closed, head dips slowly and rises"),
    Clip("listening_lean", "loop", ("listening", "listeningForWakeWord"), 3.0,
         "leans in slightly and listens attentively, small nod"),
)
CLIP_IDS = tuple(c.id for c in CLIPS)


# ------------------------------------------------------------------------------------------- the rest pose
@dataclass
class Look:
    rest_rgba: np.ndarray  # (S, S, 4) uint8 at the phone canvas
    face: tuple[int, int, int, int]  # x, y, w, h in that canvas
    source: str
    mouth_layer: bool = False


def _square_rgba(img: Image.Image, size: int) -> np.ndarray:
    img = img.convert("RGBA")
    w, h = img.size
    s = max(w, h)
    canvas = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    canvas.paste(img, ((s - w) // 2, (s - h) // 2))
    return np.asarray(canvas.resize((size, size), Image.LANCZOS)).copy()


def load_look(*, alive_dir: Optional[Path] = None, look: Optional[Path] = None,
              face_box: Optional[Sequence[int]] = None, size: int = TARGETS[PHONE]) -> Look:
    if alive_dir is not None:
        folder = Path(alive_dir) / PHONE if (Path(alive_dir) / PHONE / "manifest.json").is_file() else Path(alive_dir)
        mpath = folder / "manifest.json"
        if not mpath.is_file():
            raise StudioError(f"No amika-alive/1 manifest at {folder} (expected <alive>/phone/manifest.json).")
        m = read_json(mpath)
        if m.get("schema") != "amika-alive/1":
            raise StudioError(f"{mpath} is not an amika-alive/1 manifest.")
        base = Image.open(folder / m["base"])
        cw = float(m["canvas"]["width"])
        rest = _square_rgba(base, size)
        k = size / cw
        source = "alive"
        f = (m.get("regions") or {}).get("face")
        if face_box is None and f:
            face_box = [f["x"] * k, f["y"] * k, f["width"] * k, f["height"] * k]
        if face_box is None:  # manifests before regions.face: the union of the eye and mouth patches, padded
            boxes = [st for name in ("eyes", "mouth") for st in ((m.get("layers") or {}).get(name) or {}).get("states", {}).values()
                     if isinstance(st, dict) and st.get("file")]
            if boxes:
                x0 = min(b["x"] for b in boxes); y0 = min(b["y"] for b in boxes)
                x1 = max(b["x"] + b["width"] for b in boxes); y1 = max(b["y"] + b["height"] for b in boxes)
                px, py = (x1 - x0) * 0.25, (y1 - y0) * 0.35
                x0, y0 = max(0.0, x0 - px), max(0.0, y0 - py)
                x1, y1 = min(cw, x1 + px), min(cw, y1 + py)
                face_box = [x0 * k, y0 * k, (x1 - x0) * k, (y1 - y0) * k]
                source = "alive+patch-union-face-box"
        has_mouth = "mouth" in (m.get("layers") or {})
    elif look is not None:
        rest = _square_rgba(Image.open(look), size)
        has_mouth = False
        source = "look"
    else:
        raise StudioError("Give --alive (the alive art folder) or --look (an image) for the rest pose.")
    if face_box is None:  # no box given: the upper middle, where a portrait's face is; said in the manifest
        face_box = [size * 0.3, size * 0.12, size * 0.4, size * 0.4]
        source += "+default-face-box"
    x, y, w, h = (int(round(v)) for v in face_box)
    if w < 8 or h < 8 or x < 0 or y < 0 or x + w > size or y + h > size:
        raise StudioError(f"The face box {face_box} is not inside the {size} px canvas.")
    return Look(rest, (x, y, w, h), source, has_mouth)


def over(rgba: np.ndarray, colour: Sequence[int]) -> np.ndarray:
    a = rgba[..., 3:4].astype(np.float32) / 255
    out = rgba[..., :3].astype(np.float32) * a + np.array(colour, np.float32) * (1 - a)
    return np.clip(np.round(out), 0, 255).astype(np.uint8)


def key_alpha(rgb: np.ndarray, key: Sequence[int] = KEY, near: float = KEY_NEAR, far: float = KEY_FAR) -> np.ndarray:
    """Alpha from distance to the key colour: 0 within `near`, 255 beyond `far`, a ramp between (soft edges)."""
    d = np.sqrt(((rgb.astype(np.float32) - np.array(key, np.float32)) ** 2).sum(axis=-1))
    return np.clip((d - near) / (far - near) * 255, 0, 255).astype(np.uint8)


def key_clearance(rest_rgba: np.ndarray, key: Sequence[int]) -> float:
    """How far the look's own colours stay from `key`: the distance below which only 0.1 % of its opaque pixels fall.
    Under KEY_FAR, parts of the look itself would be keyed out (holes)."""
    solid = rest_rgba[..., :3][rest_rgba[..., 3] >= 128].astype(np.float32)
    if len(solid) == 0:
        return 441.0
    if len(solid) > 200_000:
        solid = solid[:: len(solid) // 200_000]
    d = np.sqrt(((solid - np.array(key, np.float32)) ** 2).sum(axis=-1))
    return float(np.percentile(d, 0.1))


def choose_key(rest_rgba: np.ndarray, candidates: Sequence[Sequence[int]] = KEY_CANDIDATES,
               margin: float = 30.0) -> tuple[tuple[int, int, int], float]:
    """The key colour to put behind this look: the usual green when the look stays clear of it, else the candidate
    the look's colours are farthest from. Returns (key, clearance)."""
    first = key_clearance(rest_rgba, candidates[0])
    if first >= KEY_FAR + margin:
        return tuple(int(v) for v in candidates[0]), first  # type: ignore[return-value]
    scored = [(key_clearance(rest_rgba, c), -i, c) for i, c in enumerate(candidates)]
    clearance, _, best = max(scored)
    return tuple(int(v) for v in best), clearance  # type: ignore[return-value]


def despill(rgb: np.ndarray, alpha: np.ndarray, key: Sequence[int]) -> np.ndarray:
    """Takes the key colour out of the colour of half-transparent edge pixels (a pixel seen as a mix of the look and
    the key: colour = (seen - (1 - a) * key) / a, with a kept above 0.25 so noise is not blown up) and blanks fully
    transparent pixels, so no key colour is left in the colour half of a packed-alpha clip."""
    a = (alpha.astype(np.float32) / 255)[..., None]
    k = np.array(key, np.float32)
    seen = rgb.astype(np.float32)
    clean = (seen - (1 - a) * k) / np.maximum(a, 0.25)
    out = np.where(a >= 1, seen, np.where(a <= 0, 0.0, clean))
    return np.clip(np.round(out), 0, 255).astype(np.uint8)


def resize_frames(frames: np.ndarray, size: int) -> np.ndarray:
    if frames.shape[1] == size and frames.shape[2] == size:
        return frames
    return np.stack([np.asarray(Image.fromarray(f).resize((size, size), Image.LANCZOS)) for f in frames])


# ------------------------------------------------------------------------------------------- backends
class Backend(Protocol):
    name: str
    model: Optional[dict]

    def generate(self, image: np.ndarray, clip: Clip, num_frames: int, seed: int) -> np.ndarray: ...


def frames_for(seconds: float) -> int:
    """Wan renders 4k+1 frames."""
    n = int(round(seconds * GEN_FPS))
    return (n // 4) * 4 + 1


class FakeBackend:
    """No model: sways and dims the image so every later step has real work (tests, `--dry-run`, CI)."""

    name = "fake"
    model: Optional[dict] = None

    def __init__(self, size: int = 128) -> None:
        self.size = size
        self.settings = {"size": size}

    def generate(self, image: np.ndarray, clip: Clip, num_frames: int, seed: int) -> np.ndarray:
        rng = np.random.default_rng(seed + sum(map(ord, clip.id)))
        small = np.asarray(Image.fromarray(image).resize((self.size, self.size), Image.BILINEAR))
        amp = 1 + int(rng.integers(1, 4))
        out = []
        for i in range(num_frames):
            t = i / max(1, num_frames - 1)
            dx = int(round(amp * math.sin(2 * math.pi * t)))
            dy = int(round(amp * 0.5 * math.sin(4 * math.pi * t) + 2 * t))  # drifts: the end is not quite the start
            f = np.roll(np.roll(small, dx, axis=1), dy, axis=0).astype(np.float32)
            f *= 1 - 0.05 * math.sin(math.pi * t)
            out.append(np.clip(f, 0, 255).astype(np.uint8))
        return np.stack(out)


class Wan22Backend:
    """Wan 2.2 TI2V-5B (Apache-2.0) through diffusers, from the pinned local copy. Runs only on the user's PC (GPU)."""

    name = "wan22-ti2v-5b"

    def __init__(self, model_dir: Path, width: int = 704, height: int = 704, steps: int = 40,
                 guidance: float = 5.0, offload: bool = True) -> None:
        self.model_dir = Path(model_dir)
        self.width, self.height, self.steps, self.guidance, self.offload = width, height, steps, guidance, offload
        self.model = {"id": WAN22_TI2V_5B.repo, "revision": WAN22_TI2V_5B.revision, "license": WAN22_TI2V_5B.license}
        self.settings = {"width": width, "height": height, "steps": steps, "guidance": guidance}
        self._pipe = None

    def _load(self):
        if self._pipe is None:
            try:
                import torch
                from diffusers import AutoencoderKLWan, WanImageToVideoPipeline
            except ImportError as exc:
                raise StudioError("The motion venv needs torch and diffusers (studio/requirements-motion.txt).") from exc
            vae = AutoencoderKLWan.from_pretrained(self.model_dir, subfolder="vae", torch_dtype=torch.float32)
            pipe = WanImageToVideoPipeline.from_pretrained(self.model_dir, vae=vae, torch_dtype=torch.bfloat16)
            if self.offload:
                pipe.enable_model_cpu_offload()
            else:
                pipe.to("cuda")
            self._pipe = (pipe, torch)
        return self._pipe

    def generate(self, image: np.ndarray, clip: Clip, num_frames: int, seed: int) -> np.ndarray:
        pipe, torch = self._load()
        img = Image.fromarray(image).resize((self.width, self.height), Image.LANCZOS)
        result = pipe(image=img, prompt=f"{clip.prompt}, {STYLE}", negative_prompt=NEGATIVE, height=self.height,
                      width=self.width, num_frames=num_frames, guidance_scale=self.guidance,
                      num_inference_steps=self.steps, generator=torch.Generator("cpu").manual_seed(seed),
                      output_type="np")
        frames = np.asarray(result.frames[0])
        return np.clip(np.round(frames * 255), 0, 255).astype(np.uint8)


MLX_GEN_VERSION = "0.41.1"  # studio/requirements-motion-mac.txt; the flags below were read from this version's source
MLX_GEN_TOOL = "mlxgen-generate-wan"
MlxRunner = Callable[[list[str], dict[str, str]], None]


def read_video_frames(path: Path, width: int, height: int) -> np.ndarray:
    """Every frame of a video as RGB (N, height, width, 3), through ffmpeg."""
    if not has_ffmpeg():
        raise StudioError("ffmpeg is needed to read the generated clip (Mac: brew install ffmpeg).")
    r = subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-i", str(path), "-f", "rawvideo",
                        "-pix_fmt", "rgb24", "-s", f"{width}x{height}", "-"], capture_output=True)
    frame = width * height * 3
    if r.returncode != 0 or len(r.stdout) < frame:
        raise StudioError(f"ffmpeg could not read {Path(path).name}: {r.stderr.decode(errors='replace')[-300:]}")
    n = len(r.stdout) // frame
    return np.frombuffer(r.stdout[: n * frame], np.uint8).reshape(n, height, width, 3).copy()


class MlxGenBackend:
    """Wan 2.2 TI2V-5B on an Apple Silicon Mac through mlx-gen (MIT, PyPI; MLX is Apple's array framework), from the
    same pinned weights the NVIDIA backend uses. mlx-gen is run as its own program (`mlxgen-generate-wan`, in the
    motion venv), one clip per run, and told to stay offline: it finds the weights through a Hugging Face cache folder
    this backend builds as a link to the pinned copy, so it either uses the files this project hashed or stops.

    Written from mlx-gen 0.41.1's source; never run by this project (no Mac in its build environment): not measured."""

    name = "mlx-gen-wan22-ti2v-5b"

    def __init__(self, model_dir: Path, work_dir: Path, width: int = 704, height: int = 704, steps: int = 40,
                 guidance: float = 5.0, quantize: int = 8, low_ram: bool = False,
                 runner: Optional[MlxRunner] = None, tool: Optional[str] = None) -> None:
        self.model_dir, self.work_dir = Path(model_dir), Path(work_dir)
        self.width, self.height, self.steps, self.guidance = width, height, steps, guidance
        self.quantize, self.low_ram = quantize, low_ram
        self.runner = runner or self._run
        self.tool = tool
        self.model = {"id": WAN22_TI2V_5B.repo, "revision": WAN22_TI2V_5B.revision, "license": WAN22_TI2V_5B.license}
        self.settings = {"width": width, "height": height, "steps": steps, "guidance": guidance,
                         "quantize": quantize, "mlx_gen": MLX_GEN_VERSION}

    def find_tool(self) -> str:
        if self.tool:
            return self.tool
        beside = Path(sys.executable).parent / MLX_GEN_TOOL
        found = str(beside) if beside.is_file() else shutil.which(MLX_GEN_TOOL)
        if not found:
            raise StudioError(f"{MLX_GEN_TOOL} was not found. Make the motion venv on the Mac (docs/STUDIO.md): "
                              "python3 -m venv studio/.venv-motion && studio/.venv-motion/bin/pip install -r "
                              "studio/requirements-motion-mac.txt")
        return found

    def cache_dir(self) -> Path:
        """A Hugging Face cache holding one snapshot: the pinned revision, as a link to the pinned copy."""
        cache = self.model_dir.parent / "hf-cache"
        repo = cache / ("models--" + WAN22_TI2V_5B.repo.replace("/", "--"))
        snap = repo / "snapshots" / WAN22_TI2V_5B.revision
        (repo / "refs").mkdir(parents=True, exist_ok=True)
        (repo / "refs" / "main").write_text(WAN22_TI2V_5B.revision)
        snap.parent.mkdir(parents=True, exist_ok=True)
        if snap.is_symlink() and snap.resolve() != self.model_dir.resolve():
            snap.unlink()
        if not snap.exists():
            os.symlink(self.model_dir.resolve(), snap, target_is_directory=True)
        return cache

    def command(self, image: Path, clip: Clip, num_frames: int, seed: int, output: Path) -> list[str]:
        cmd = [self.find_tool(), "--model", "wan2.2-ti2v-5b", "--image-path", str(image),
               "--prompt", f"{clip.prompt}, {STYLE}", "--negative-prompt", NEGATIVE,
               "--width", str(self.width), "--height", str(self.height), "--frames", str(num_frames),
               "--fps", str(GEN_FPS), "--steps", str(self.steps), "--guidance", f"{self.guidance:g}",
               "--seed", str(seed), "--output", str(output)]
        if self.quantize:
            cmd += ["--quantize", str(self.quantize)]
        if self.low_ram:
            cmd.append("--low-ram")
        return cmd

    def environment(self) -> dict[str, str]:
        env = dict(os.environ)
        env["HF_HUB_CACHE"] = str(self.cache_dir())
        env["HF_HUB_OFFLINE"] = "1"  # never an unpinned download: the pinned copy or nothing
        return env

    @staticmethod
    def _run(cmd: list[str], env: dict[str, str]) -> None:
        r = subprocess.run(cmd, env=env)  # its progress goes straight to the terminal
        if r.returncode != 0:
            raise StudioError(f"mlx-gen stopped with code {r.returncode} (its own message is above). If it ran out of "
                              "memory, try --low-ram, a smaller --size, or fewer --steps.")

    def generate(self, image: np.ndarray, clip: Clip, num_frames: int, seed: int) -> np.ndarray:
        self.work_dir.mkdir(parents=True, exist_ok=True)
        start = self.work_dir / f"{clip.id}.png"
        Image.fromarray(image).resize((self.width, self.height), Image.LANCZOS).save(start)
        output = self.work_dir / f"{clip.id}.mp4"
        output.unlink(missing_ok=True)
        self.runner(self.command(start, clip, num_frames, seed, output), self.environment())
        if not output.is_file():
            raise StudioError(f"mlx-gen wrote no video for {clip.id}.")
        frames = read_video_frames(output, self.width, self.height)
        start.unlink(missing_ok=True)
        output.unlink(missing_ok=True)
        return frames


# ------------------------------------------------------------------------------------------- loop closure
def frame_diff(a: np.ndarray, b: np.ndarray) -> float:
    """Mean absolute difference, 0..1."""
    return float(np.abs(a.astype(np.int16) - b.astype(np.int16)).mean() / 255)


@dataclass
class Closed:
    frames: np.ndarray
    cut: int
    end_diff_before: float
    rest_seam: float


def close_loop(frames: np.ndarray, rest: np.ndarray, fade: int = 8, min_keep: float = 0.6) -> Closed:
    """Start and end on `rest` exactly. The cut is the frame after `min_keep` of the clip nearest the rest pose; the
    `fade` frames before it blend into rest. `rest_seam` is the largest step between neighbouring frames in the faded
    tail (what a viewer sees as a jump), against the clip's own median step."""
    n = len(frames)
    lo = max(2, int(n * min_keep))
    dists = [frame_diff(frames[i], rest) for i in range(lo, n)]
    cut = lo + int(np.argmin(dists)) if dists else n - 1
    out = frames[: cut + 1].astype(np.float32).copy()
    out[0] = rest
    fade = max(1, min(fade, cut // 3))
    for j in range(fade + 1):
        i = cut - fade + j
        w = j / fade  # 0 at the start of the fade, 1 at the cut
        w = w * w * (3 - 2 * w)  # smoothstep
        out[i] = out[i] * (1 - w) + rest.astype(np.float32) * w
    out[-1] = rest
    res = np.clip(np.round(out), 0, 255).astype(np.uint8)
    steps = [frame_diff(res[i], res[i + 1]) for i in range(len(res) - 1)]
    tail = steps[-(fade + 1):]
    return Closed(res, cut, round(frame_diff(frames[-1], rest), 4), round(max(tail) if tail else 0.0, 4))


# ------------------------------------------------------------------------------------------- the face
def _gray(rgb: np.ndarray) -> np.ndarray:
    return rgb[..., :3].astype(np.float64) @ np.array([0.299, 0.587, 0.114])


def ssim(a: np.ndarray, b: np.ndarray) -> float:
    """SSIM of two grayscale images (Gaussian window, sigma 1.5, the usual constants for 0..255)."""
    from scipy.ndimage import gaussian_filter

    c1, c2 = (0.01 * 255) ** 2, (0.03 * 255) ** 2
    mu_a, mu_b = gaussian_filter(a, 1.5), gaussian_filter(b, 1.5)
    va = gaussian_filter(a * a, 1.5) - mu_a ** 2
    vb = gaussian_filter(b * b, 1.5) - mu_b ** 2
    cov = gaussian_filter(a * b, 1.5) - mu_a * mu_b
    m = ((2 * mu_a * mu_b + c1) * (2 * cov + c2)) / ((mu_a ** 2 + mu_b ** 2 + c1) * (va + vb + c2))
    return float(m.mean())


def ncc_map(image: np.ndarray, template: np.ndarray) -> np.ndarray:
    """Normalised cross-correlation of `template` at every position inside `image` (valid positions only), via FFT
    and running sums (the usual match-template formula)."""
    from scipy.signal import fftconvolve

    th, tw = template.shape
    t = template - template.mean()
    tnorm = math.sqrt(float((t * t).sum())) + 1e-9
    num = fftconvolve(image, t[::-1, ::-1], mode="valid")
    ones = np.ones((th, tw))
    s1 = fftconvolve(image, ones, mode="valid")
    s2 = fftconvolve(image * image, ones, mode="valid")
    var = np.maximum(s2 - s1 * s1 / (th * tw), 0)
    return num / (np.sqrt(var) * tnorm + 1e-9)


def track_face(frames: np.ndarray, face: tuple[int, int, int, int], search: float = 0.12,
               work: int = 256) -> list[tuple[int, int]]:
    """The face box's offset (canvas px) in each frame: normalised cross-correlation of the rest face over a window
    of +-`search` of the canvas around the last position, on frames scaled to `work` px."""
    size = frames.shape[1]
    k = min(1.0, work / size)
    x, y, w, h = (int(round(v * k)) for v in face)
    small = [_gray(f) for f in (resize_frames(frames, int(round(size * k))) if k < 1 else frames)]
    n = small[0].shape[0]
    tmpl = small[0][y:y + h, x:x + w]
    r = max(2, int(n * search))
    offs = [(0, 0)]
    dx = dy = 0
    for g in small[1:]:
        x0, y0 = max(0, x + dx - r), max(0, y + dy - r)
        x1, y1 = min(n, x + dx + r + w), min(n, y + dy + r + h)
        m = ncc_map(g[y0:y1, x0:x1], tmpl)
        iy, ix = np.unravel_index(int(np.argmax(m)), m.shape)
        dx, dy = x0 + int(ix) - x, y0 + int(iy) - y
        offs.append((dx, dy))
    return [(int(round(ox / k)), int(round(oy / k))) for ox, oy in offs]


def face_scores(frames: np.ndarray, face: tuple[int, int, int, int], offsets: list[tuple[int, int]]) -> list[float]:
    """SSIM of the tracked face against the rest face. A face box pushed partly off the canvas is compared on the part
    that is still inside (the same part of the rest face); less than 8 px left scores 0."""
    x, y, w, h = face
    size_y, size_x = frames[0].shape[:2]
    ref = _gray(frames[0][y:y + h, x:x + w])
    scores = []
    for f, (ox, oy) in zip(frames, offsets):
        x0, y0 = max(0, x + ox), max(0, y + oy)
        x1, y1 = min(size_x, x + ox + w), min(size_y, y + oy + h)
        if x1 - x0 < 8 or y1 - y0 < 8:
            scores.append(0.0)
            continue
        part = ref[y0 - (y + oy):y1 - (y + oy), x0 - (x + ox):x1 - (x + ox)]
        scores.append(ssim(_gray(f[y0:y1, x0:x1]), part))
    return scores


def resample(seq: Sequence, src_fps: float, dst_fps: float) -> list:
    """Every frame the destination rate shows, nearest in time; the last frame (the rest pose) is always kept."""
    n = len(seq)
    count = max(2, int(round((n - 1) * dst_fps / src_fps)) + 1)
    idx = [min(n - 1, int(round(i * src_fps / dst_fps))) for i in range(count)]
    idx[-1] = n - 1
    return [seq[i] for i in idx]


# ------------------------------------------------------------------------------------------- encoding
Encoder = Callable[[list[np.ndarray], Path, int, str], str]  # frames (RGB), file, fps, "watch"|"phone" -> codec


def has_ffmpeg() -> bool:
    return shutil.which("ffmpeg") is not None


def ffmpeg_encoder(frames: list[np.ndarray], path: Path, fps: int, kind: str, crf: Optional[int] = None) -> str:
    """Raw RGB frames into ffmpeg: Watch HEVC (`hvc1`, which AVPlayer on watchOS plays), iPhone H.264."""
    h, w = frames[0].shape[:2]
    if kind == "watch":
        codec, args = "hevc", ["-c:v", "libx265", "-crf", str(crf or 30), "-preset", "slow", "-tag:v", "hvc1",
                               "-x265-params", "log-level=error"]
    else:
        codec, args = "h264", ["-c:v", "libx264", "-crf", str(crf or 20), "-preset", "slow", "-profile:v", "high"]
    tmp = path.with_name(path.name + ".part.mp4")
    cmd = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24",
           "-s", f"{w}x{h}", "-r", str(fps), "-i", "-", *args, "-pix_fmt", "yuv420p", "-movflags", "+faststart",
           "-an", str(tmp)]
    r = subprocess.run(cmd, input=b"".join(f.tobytes() for f in frames), capture_output=True)
    if r.returncode != 0:
        raise StudioError(f"ffmpeg could not encode {path.name}: {r.stderr.decode(errors='replace')[-300:]}")
    tmp.replace(path)
    return codec


def raw_encoder(frames: list[np.ndarray], path: Path, fps: int, kind: str, crf: Optional[int] = None) -> str:
    """Stand-in when ffmpeg is missing (only allowed for tests): zlib of the raw frames, codec "raw"."""
    import zlib

    atomic_write_bytes(path, zlib.compress(b"".join(f.tobytes() for f in frames), 1))
    return "raw"


def pack_alpha(rgb: np.ndarray, alpha: np.ndarray) -> np.ndarray:
    """Colour left half, alpha right half (grey): plain H.264 everywhere, the player recombines."""
    return np.concatenate([rgb, np.repeat(alpha[..., None], 3, axis=-1)], axis=1)


# ------------------------------------------------------------------------------------------- the job
@dataclass
class ClipResult:
    clip: Clip
    frames: np.ndarray  # closed, phone canvas, RGB over key colour
    closed: Closed
    offsets: list[tuple[int, int]]
    scores: list[float]
    seconds_generating: float


@dataclass
class MotionResult:
    manifests: dict[str, Path] = field(default_factory=dict)
    report: dict = field(default_factory=dict)


def _save_frames(path: Path, frames: np.ndarray) -> None:
    import io

    buf = io.BytesIO()
    np.savez_compressed(buf, frames=frames)
    atomic_write_bytes(path, buf.getvalue())


def run(out_dir: Path, out: Out, look: Look, *, backend: Backend, clips: Sequence[str] = CLIP_IDS,
        targets: Sequence[str] = tuple(TARGETS), seed: int = 1234, encoder: Optional[Encoder] = None,
        watch_budget: int = WATCH_BUDGET, reference: Optional[str] = None) -> MotionResult:
    folder = Path(out_dir) / "motion"
    (folder / "frames").mkdir(parents=True, exist_ok=True)
    state = JobState(folder, "motion")
    chosen = [c for c in CLIPS if c.id in set(clips)]
    unknown = sorted(set(clips) - set(CLIP_IDS))
    if unknown:
        raise StudioError(f"Unknown clip(s): {', '.join(unknown)}. Clips: {', '.join(CLIP_IDS)}.")
    bad = sorted(set(targets) - set(TARGETS))
    if bad:
        raise StudioError(f"Unknown target(s): {', '.join(bad)}. Targets: {', '.join(TARGETS)}.")
    if encoder is None:
        if not has_ffmpeg():
            raise StudioError("ffmpeg is needed to encode the clips (Mac: brew install ffmpeg; Windows: winget install "
                              "ffmpeg; https://ffmpeg.org).")
        encoder = ffmpeg_encoder
    size = look.rest_rgba.shape[0]
    key_colour, clearance = choose_key(look.rest_rgba)
    if key_colour != KEY:
        out.say(f"The look has colours near chroma green: keying on {key_colour} instead.")
    if clearance < KEY_FAR:
        out.say(f"  warning: the look comes within {clearance:.0f} of every key colour tried (under {KEY_FAR:.0f}): "
                "parts of it may turn transparent in the clips. Check the first clip.")
    rest = over(look.rest_rgba, key_colour)
    est = Estimator(len(chosen), reference)
    results: list[ClipResult] = []
    for n, clip in enumerate(chosen, 1):
        out.say(f"Clip {n}/{len(chosen)}: {clip.id} ({clip.seconds:g} s)")
        npz = folder / "frames" / f"{clip.id}.npz"
        key = {"backend": backend.name, "model": backend.model, "seed": seed, "prompt": clip.prompt, "style": STYLE,
               "seconds": clip.seconds, "rest": state_digest(rest), "settings": getattr(backend, "settings", None)}
        rec = state.done(f"generate:{clip.id}", key)
        if rec:
            raw = np.load(npz)["frames"]
            took = float(rec.get("seconds", 0.0))
            est.skip()
            out.say("  generated in an earlier run (resumed)")
        else:
            t0 = time.monotonic()
            raw = backend.generate(rest, clip, frames_for(clip.seconds), seed)
            raw = resize_frames(raw, size)
            took = time.monotonic() - t0
            _save_frames(npz, raw)
            state.finish(f"generate:{clip.id}", [npz], key, seconds=round(took, 1))
            est.record(took)
            out.say(f"  generated {len(raw)} frames in {took:.1f} s")
        closed = close_loop(raw, rest)
        offsets = track_face(closed.frames, look.face)
        scores = face_scores(closed.frames, look.face, offsets)
        out.say(f"  loop closed at frame {closed.cut} (end was {closed.end_diff_before:.3f} from rest; seam step "
                f"{closed.rest_seam:.3f}); face similarity min {min(scores):.3f}, mean {np.mean(scores):.3f}")
        out.say("  " + est.line())
        results.append(ClipResult(clip, closed.frames, closed, offsets, scores, took))
    result = MotionResult()
    for target in targets:
        result.manifests[target] = encode_target(folder, target, look, results, backend, encoder, watch_budget, out,
                                                 key_colour)
    report = {"schema": "amika-motion-report/1", "backend": backend.name, "model": backend.model, "seed": seed,
              "look_source": look.source, "key_colour": list(key_colour), "key_clearance": round(clearance, 1),
              "clips": [{"id": r.clip.id, "frames": int(len(r.frames)), "generate_s": round(r.seconds_generating, 1),
                         "cut": r.closed.cut, "end_diff_before": r.closed.end_diff_before,
                         "rest_seam": r.closed.rest_seam, "face_similarity_min": round(min(r.scores), 4),
                         "face_similarity_mean": round(float(np.mean(r.scores)), 4)} for r in results],
              "targets": {t: read_json(p)["bytes_total"] for t, p in result.manifests.items()},
              "note": "face similarity is SSIM of the tracked face against the rest face; identity as a person sees it "
                      "is not measured"}
    atomic_write_json(folder / "motion_report.json", report)
    result.report = report
    return result


def state_digest(a: np.ndarray) -> str:
    import hashlib

    return hashlib.sha256(np.ascontiguousarray(a).tobytes()).hexdigest()[:16]


def encode_target(folder: Path, target: str, look: Look, results: list[ClipResult], backend: Backend,
                  encoder: Encoder, watch_budget: int, out: Out, key_colour: Sequence[int] = KEY) -> Path:
    size = TARGETS[target]
    tdir = folder / target
    tdir.mkdir(parents=True, exist_ok=True)
    watch = target != PHONE
    fps = WATCH_FPS if watch else PHONE_FPS
    scale = size / look.rest_rgba.shape[0]
    crf_steps = (None, 34, 38) if watch else (None,)
    for crf in crf_steps:  # over the Watch budget: encode again smaller, twice at most
        clips_json = []
        for r in results:
            frames = resample(list(r.frames), GEN_FPS, fps)
            offs = resample(r.offsets, GEN_FPS, fps)
            small = resize_frames(np.stack(frames), size)
            alpha = key_alpha(small, key_colour)
            small = np.stack([despill(f, a, key_colour) for f, a in zip(small, alpha)])
            if watch:
                shown = [over(np.concatenate([f, a[..., None]], axis=-1), (0, 0, 0)) for f, a in zip(small, alpha)]
                alpha_mode = "none"
            else:
                shown = [pack_alpha(f, a) for f, a in zip(small, alpha)]
                alpha_mode = "packed_right"
            path = tdir / f"{r.clip.id}.mp4"
            codec = encoder(shown, path, fps, "watch" if watch else "phone", crf) if crf else \
                encoder(shown, path, fps, "watch" if watch else "phone")
            clips_json.append({
                "id": r.clip.id, "kind": r.clip.kind, "states": list(r.clip.states), "cue": r.clip.cue or None,
                "file": path.name, "codec": codec, "alpha": alpha_mode, "fps": fps, "frame_count": len(shown),
                "duration_ms": int(round((len(shown) - 1) * 1000 / fps)), "bytes": path.stat().st_size,
                "sha256": sha256_file(path), "starts_on_rest": True, "ends_on_rest": True,
                "rest_seam": r.closed.rest_seam,
                "face_similarity": {"min": round(min(r.scores), 4), "mean": round(float(np.mean(r.scores)), 4)},
                "mouth_overlay": r.clip.mouth_overlay and look.mouth_layer,
                "mouth_track": [[round(dx * scale, 2), round(dy * scale, 2), 1.0] for dx, dy in offs],
            })
        total = sum(c["bytes"] for c in clips_json)
        if not watch or total <= watch_budget:
            break
        out.say(f"  {target}: {total / 1024:.0f} KB is over the {watch_budget / 1024:.0f} KB budget; encoding smaller")
    rest_file = tdir / "rest.png"
    rest_small = np.asarray(Image.fromarray(look.rest_rgba).resize((size, size), Image.LANCZOS))
    buf = Image.fromarray(rest_small if not watch else over(rest_small, (0, 0, 0)))
    import io

    b = io.BytesIO()
    buf.save(b, format="PNG", optimize=True)
    atomic_write_bytes(rest_file, b.getvalue())
    total = sum(c["bytes"] for c in clips_json)
    manifest = {
        "schema": SCHEMA, "target": target, "canvas": {"width": size, "height": size}, "fps": fps,
        "rest": rest_file.name, "background": "#000000" if watch else None,
        "model": backend.model or {"id": backend.name, "revision": None, "license": None},
        "clips": clips_json, "bytes_total": total, "budget_bytes": watch_budget if watch else None,
        "within_budget": (total <= watch_budget) if watch else None,
        "credits": [f"Motion: {backend.model['id']} ({backend.model['license']})"] if backend.model else [],
    }
    mpath = tdir / "motion_manifest.json"
    atomic_write_json(mpath, manifest)
    out.say(f"  {target}: {len(clips_json)} clips, {total / 1024:.0f} KB" +
            ("" if not watch else f" (budget {watch_budget / 1024:.0f} KB{'' if total <= watch_budget else ', OVER'})"))
    return mpath


def validate_manifest(m: dict) -> list[str]:
    """What a reader may rely on; [] when the manifest keeps every promise."""
    problems = []
    if m.get("schema") != SCHEMA:
        problems.append("schema")
    if m.get("target") not in TARGETS:
        problems.append("target")
    for c in m.get("clips", []):
        if len(c.get("mouth_track", [])) != c.get("frame_count"):
            problems.append(f"{c.get('id')}: mouth_track length")
        if c.get("kind") not in ("loop", "gesture"):
            problems.append(f"{c.get('id')}: kind")
        if not (c.get("starts_on_rest") and c.get("ends_on_rest")):
            problems.append(f"{c.get('id')}: rest")
    if m.get("bytes_total") != sum(c.get("bytes", 0) for c in m.get("clips", [])):
        problems.append("bytes_total")
    return problems


def model_folder(out_dir: Path) -> Path:
    return Path(out_dir) / "models" / "Wan2.2-TI2V-5B-Diffusers"


def describe_clips() -> str:
    return "\n".join(f"  {c.id:16s} {c.kind:7s} {c.seconds:>4g} s  {', '.join(c.states) or c.cue}" for c in CLIPS)


def load_manifest(path: Path) -> dict:
    return json.loads(Path(path).read_text())
