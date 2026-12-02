#!/usr/bin/env python3
"""Shared core of the alive-art tools (art/layers.py, art/pose.py): one locked
portrait in, a base image plus small feathered patches out, with the manifest
the apps read (art/MANIFEST.md, schema "amika-alive/1").

Pure numpy + Pillow; no model is loaded here, so everything in this file is
tested on synthetic images in CI. OpenCV is used only by detect_face() and is
imported there.

Privacy (D-009): inputs and outputs stay in art/private/, art/out/ (both
git-ignored) or outside the repository; check_paths() refuses anything else.

    python art/alive.py validate art/out/alive/layers/watch-41/manifest.json
    python art/alive.py compare art/out/alive/layers art/out/alive/pose
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import sys
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np
from PIL import Image

ART_DIR = Path(__file__).resolve().parent
REPO_ROOT = ART_DIR.parent
PRIVATE_DIR = ART_DIR / "private"
OUT_DIR = ART_DIR / "out"

SCHEMA = "amika-alive/1"

# Sprite side in px per Watch case: 0.74 x the screen width in px, rounded to an
# even number (40 mm: 324 px wide -> 240, spec 4.5's size). Screen widths: Apple's
# published resolutions for each case size.
WATCH_SCREEN_WIDTH = {"watch-40": 324, "watch-41": 352, "watch-42": 374, "watch-44": 368,
                      "watch-45": 396, "watch-46": 416, "watch-49": 410}
WATCH_SIDES = {t: 2 * round(0.74 * w / 2) for t, w in WATCH_SCREEN_WIDTH.items()}
PHONE_SIDE = 1024
TARGETS = {**WATCH_SIDES, "phone": PHONE_SIDE}
WATCH_BUDGET_BYTES = 200_000  # spec 4.5 "< 200KB", per Watch target (one size ships per device)

EYE_STATES = ("open", "half", "closed", "happy_closed", "surprised", "look_up")
MOUTH_STATES = ("closed", "a", "i", "u", "e", "o", "smile", "frown")
BROW_STATES = ("raised", "sad")
BLUSH_STATES = ("on",)
LAYER_STATES = {"eyes": EYE_STATES, "mouth": MOUTH_STATES, "brows": BROW_STATES, "blush": BLUSH_STATES}
LAYER_ORDER = ("eyes", "brows", "mouth", "blush")  # composite order over the base
LAYER_DEFAULTS = {"eyes": "open", "mouth": "closed", "brows": None, "blush": None}
# The states the runtime cannot do without (AliveManifest.validate in AmikaCore): it blinks with
# eyes.closed and lip-syncs with mouth.a, and shows the drawn placeholder for a set lacking either.
REQUIRED_STATES = {"eyes": ("closed",), "mouth": ("a",)}

# Spec 4.5's avatar states -> layer states. The runtime may override.
EMOTIONS = {
    "idle": {"eyes": "open", "mouth": "closed"},
    "listening": {"eyes": "open", "mouth": "closed"},
    "thinking": {"eyes": "look_up", "mouth": "closed"},
    "talking": {"eyes": "open", "mouth": "a"},
    "happy": {"eyes": "happy_closed", "mouth": "smile", "blush": "on"},
    "sad": {"eyes": "half", "mouth": "frown", "brows": "sad"},
    "alert": {"eyes": "surprised", "mouth": "o", "brows": "raised"},
}

# Judges (art/test_alive.py and the reports): a closed eye keeps at most this
# fraction of the open eye's own pixels (eye_openness); a seam raises edge energy at the mask
# border by at most this factor over the base.
CLOSED_EYE_MAX_RATIO = 0.4
HEAD_AXES = ("yaw", "pitch", "roll")   # per-frame head pose in sequences, each in [-1, 1]
SEAM_MAX_RATIO = 1.5
# Largest per-channel difference allowed between an exported patch drawn over its exported base
# and the full-size composite brought to that size (test_alive.py measures it on synthetic art).
EXPORT_MAX_ERROR = 1


# ---------------------------------------------------------------- paths

def _inside(path: Path, parent: Path) -> bool:
    try:
        path.resolve().relative_to(parent.resolve())
        return True
    except ValueError:
        return False


def check_paths(inputs: list[Path] = (), outputs: list[Path] = ()) -> list[str]:
    """D-009: images may live in art/private/, art/out/ or outside the repository."""
    problems = []
    for kind, paths in (("input", inputs), ("output", outputs)):
        for p in paths:
            p = Path(p).expanduser()
            if _inside(p, REPO_ROOT) and not (_inside(p, PRIVATE_DIR) or _inside(p, OUT_DIR)):
                problems.append(f"{kind} {p} is inside the repository; use art/private/ or art/out/ "
                                "(git-ignored) or a folder outside the repository")
    return problems


# ---------------------------------------------------------------- geometry

@dataclass(frozen=True)
class Box:
    x: int
    y: int
    w: int
    h: int

    @property
    def x2(self) -> int:
        return self.x + self.w

    @property
    def y2(self) -> int:
        return self.y + self.h

    @property
    def cx(self) -> float:
        return self.x + self.w / 2

    @property
    def cy(self) -> float:
        return self.y + self.h / 2

    def union(self, other: "Box") -> "Box":
        x, y = min(self.x, other.x), min(self.y, other.y)
        return Box(x, y, max(self.x2, other.x2) - x, max(self.y2, other.y2) - y)

    def pad(self, px: int) -> "Box":
        return Box(self.x - px, self.y - px, self.w + 2 * px, self.h + 2 * px)

    def clamp(self, width: int, height: int) -> "Box":
        x, y = max(0, self.x), max(0, self.y)
        return Box(x, y, max(0, min(width, self.x2) - x), max(0, min(height, self.y2) - y))

    def to_dict(self) -> dict:
        return {"x": self.x, "y": self.y, "width": self.w, "height": self.h}

    @staticmethod
    def from_dict(d: dict) -> "Box":
        return Box(int(d["x"]), int(d["y"]), int(d["width"]), int(d["height"]))

    @staticmethod
    def around(x0: float, y0: float, x1: float, y1: float) -> "Box":
        """Smallest integer box holding the real rectangle (rounded outward)."""
        xi, yi = math.floor(x0), math.floor(y0)
        return Box(xi, yi, math.ceil(x1) - xi, math.ceil(y1) - yi)


@dataclass(frozen=True)
class Ellipse:
    cx: float
    cy: float
    rx: float
    ry: float

    def box(self) -> Box:
        return Box.around(self.cx - self.rx, self.cy - self.ry, self.cx + self.rx, self.cy + self.ry)

    def scaled(self, s: float, dx: float = 0.0, dy: float = 0.0) -> "Ellipse":
        return Ellipse(self.cx * s + dx, self.cy * s + dy, self.rx * s, self.ry * s)


def ellipse_mask(shape: tuple[int, int], ellipses: list[Ellipse], feather: float) -> np.ndarray:
    """Float mask in [0, 1], 1 inside each ellipse, falling smoothly to exactly 0
    at its edge. `feather` is the width of the soft band as a fraction of the radius."""
    h, w = shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float64)
    out = np.zeros(shape, np.float64)
    for e in ellipses:
        d = np.sqrt(((xx + 0.5 - e.cx) / e.rx) ** 2 + ((yy + 0.5 - e.cy) / e.ry) ** 2)
        t = np.clip((1.0 - d) / max(feather, 1e-6), 0.0, 1.0)
        out = np.maximum(out, t * t * (3 - 2 * t))  # smoothstep
    return out


def box_mask(shape: tuple[int, int], box: Box, feather_px: int) -> np.ndarray:
    """Float mask in [0, 1]: 1 everywhere inside `box` (corners included), falling
    smoothly to exactly 0 at `feather_px` outside it."""
    h, w = shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float64)
    dx = np.maximum(np.maximum(box.x - (xx + 0.5), (xx + 0.5) - box.x2), 0)
    dy = np.maximum(np.maximum(box.y - (yy + 0.5), (yy + 0.5) - box.y2), 0)
    t = np.clip(1.0 - np.hypot(dx, dy) / max(feather_px, 1e-6), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- regions

@dataclass(frozen=True)
class Regions:
    """Feature regions of a face, in image px. Eyes and mouth are what get
    repainted; brows and cheeks are the optional overlays."""
    face: Box
    eye_left: Ellipse
    eye_right: Ellipse
    mouth: Ellipse
    brow_left: Ellipse
    brow_right: Ellipse
    cheek_left: Ellipse
    cheek_right: Ellipse
    keep_out: list[Ellipse] = field(default_factory=list)   # facial marks no patch may touch

    def layer_ellipses(self, layer: str) -> list[Ellipse]:
        return {"eyes": [self.eye_left, self.eye_right], "mouth": [self.mouth],
                "brows": [self.brow_left, self.brow_right],
                "blush": [self.cheek_left, self.cheek_right]}[layer]

    def scaled(self, s: float, dx: float = 0.0, dy: float = 0.0) -> "Regions":
        f = self.face
        face = Box.around(f.x * s + dx, f.y * s + dy, f.x2 * s + dx, f.y2 * s + dy)
        return Regions(face, *(getattr(self, n).scaled(s, dx, dy) for n in
                               ("eye_left", "eye_right", "mouth", "brow_left", "brow_right",
                                "cheek_left", "cheek_right")),
                       [e.scaled(s, dx, dy) for e in self.keep_out])

    def to_dict(self) -> dict:
        d = {"face": self.face.to_dict()}
        for n in ("eye_left", "eye_right", "mouth", "brow_left", "brow_right", "cheek_left", "cheek_right"):
            e = getattr(self, n)
            d[n] = {"cx": e.cx, "cy": e.cy, "rx": e.rx, "ry": e.ry}
        if self.keep_out:
            d["keep_out"] = [{"cx": e.cx, "cy": e.cy, "r": e.rx} for e in self.keep_out]
        return d

    @staticmethod
    def from_dict(d: dict) -> "Regions":
        face = Box.from_dict(d["face"])
        derived = regions_from_face(face)
        parts = {}
        for n in ("eye_left", "eye_right", "mouth", "brow_left", "brow_right", "cheek_left", "cheek_right"):
            parts[n] = Ellipse(**d[n]) if n in d else getattr(derived, n)
        keep_out = [Ellipse(float(k["cx"]), float(k["cy"]), float(k["r"]), float(k["r"]))
                    for k in d.get("keep_out", [])]
        return Regions(face, **parts, keep_out=keep_out)


def apply_keep_out(mask: np.ndarray, circles: list[Ellipse]) -> np.ndarray:
    """Zero `mask` inside each circle, hard-edged and after feathering, so a
    facial mark (a mole) is never repainted: there the patch shows the base."""
    if not circles:
        return mask
    out = mask.copy()
    yy, xx = np.mgrid[0:mask.shape[0], 0:mask.shape[1]]
    for c in circles:
        out[(xx + 0.5 - c.cx) ** 2 + (yy + 0.5 - c.cy) ** 2 <= c.rx ** 2] = 0
    return out


def regions_from_face(face: Box) -> Regions:
    """Feature regions derived from a face box by anime-face proportions.

    The box is lbpcascade_animeface's: a square from about the hairline to below
    the chin. On the stand-in (art/README.md) the eye centres sit at 43 % of its
    height and 31 %/69 % of its width, the mouth at 62.5 %, the brows (under the
    bangs) at 30 %, the blush at 53 %. A hand-written regions.json
    (Regions.to_dict) overrides any part, for faces drawn otherwise."""
    w, h, x, y = face.w, face.h, face.x, face.y

    def e(cx, cy, rx, ry):
        return Ellipse(x + cx * w, y + cy * h, rx * w, ry * h)
    return Regions(
        face=face,
        eye_left=e(0.31, 0.43, 0.105, 0.095), eye_right=e(0.69, 0.43, 0.105, 0.095),
        mouth=e(0.50, 0.625, 0.085, 0.045),
        brow_left=e(0.31, 0.30, 0.11, 0.035), brow_right=e(0.69, 0.30, 0.11, 0.035),
        cheek_left=e(0.31, 0.53, 0.07, 0.035), cheek_right=e(0.69, 0.53, 0.07, 0.035),
    )


def changed_box(a: np.ndarray, b: np.ndarray, threshold: int = 24, min_pixels: int = 4) -> Box | None:
    """Bounding box of the pixels that differ between two same-size images by
    more than `threshold` in any channel (isolated specks ignored)."""
    d = np.abs(a.astype(np.int16) - b.astype(np.int16)).max(axis=2) > threshold
    if d.sum() < min_pixels:
        return None
    # Drop single specks: keep pixels with at least 2 changed 4-neighbours.
    n = np.zeros_like(d, np.int8)
    n[1:] += d[:-1]
    n[:-1] += d[1:]
    n[:, 1:] += d[:, :-1]
    n[:, :-1] += d[:, 1:]
    d &= n >= 2
    ys, xs = np.nonzero(d)
    if len(xs) < min_pixels:
        return None
    return Box(int(xs.min()), int(ys.min()), int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1))


def box_blur(x: np.ndarray, r: int) -> np.ndarray:
    """Mean over a (2r+1) square window (edges replicated)."""
    if r <= 0:
        return x.astype(np.float64)
    p = np.pad(x.astype(np.float64), r + 1, mode="edge")
    c = p.cumsum(0).cumsum(1)
    k = 2 * r + 1
    s = c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k]
    return s[: x.shape[0], : x.shape[1]] / (k * k)


def significant_box(a: np.ndarray, b: np.ndarray, window: Box, threshold: float = 12.0,
                    blur: int = 2) -> Box | None:
    """Bounding box, inside `window`, of where two renders differ in a blob rather
    than by re-rendering noise: the per-pixel difference is averaged over a
    (2*blur+1) square first, so thin edge flicker falls under `threshold`."""
    w = window.clamp(a.shape[1], a.shape[0])
    if not (w.w and w.h):
        return None
    d = np.abs(a[w.y:w.y2, w.x:w.x2].astype(np.int16) - b[w.y:w.y2, w.x:w.x2].astype(np.int16)).max(axis=2)
    m = box_blur(d, blur) > threshold
    ys, xs = np.nonzero(m)
    if len(xs) == 0:
        return None
    return Box(w.x + int(xs.min()), w.y + int(ys.min()), int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1))


def ellipse_for_box(box: Box, margin: float = 1.25) -> Ellipse:
    """An ellipse around a box: its edge passes through the corners of the box
    scaled by margin / 1.2 about its centre. A feathered mask (ellipse_mask) is 0
    on that edge, so the box's edge midpoints are well inside but its corners
    are only faintly covered (not at all at margin 1.2 or less): right for the
    rounded blob a changed eye or mouth makes, wrong for a region that must be
    covered corner to corner (use box_mask)."""
    return Ellipse(box.cx, box.cy, box.w / 2 * math.sqrt(2) * margin / 1.2,
                   box.h / 2 * math.sqrt(2) * margin / 1.2)


# Pinned: nagadomi/lbpcascade_animeface (MIT, licence in the XML header), read 2026-12-02.
ANIMEFACE_URL = "https://raw.githubusercontent.com/nagadomi/lbpcascade_animeface/master/lbpcascade_animeface.xml"
ANIMEFACE_SHA256 = "9376d30ac38db6bda2a68b88b3b76bbd7e6aa33af47f7f5c76bc88ca75f1ce30"


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


# Every Hugging Face file the SDXL tools load, pinned by revision and sha256 (REUSE.md "Fix first" 1:
# a taken-over account served altered weights that passed Hugging Face's scans). Hashes read from the
# downloaded files on 2026-12-02 and checked against the Hub's LFS sha256 for every weight file.
# pytorch_model.bin (pickle) is left out on purpose: the loaders read safetensors only.
HF_PINS: dict[str, tuple[str, dict[str, str]]] = {
    "cagliostrolab/animagine-xl-4.0": ("2b7c1b397761bf5bd3cc42e5b39ec99314a75a96", {
        "model_index.json": "38099bdb63000c6ef48d1d0d86f3f439faad88ca3e21ad549a246ecc4bee4867",
        "scheduler/scheduler_config.json": "b48856048bbe9165658ed5830ecb9199049b3546b116d5da4df3d0d0ca864279",
        "text_encoder/config.json": "6081c0e7e9c02c78e8d932f34ef4f118c009a4321b6d708b06fb0f766dce0eca",
        "text_encoder/model.safetensors": "73528dedc471ea62c5d24bab6621e2ef6890aa136ca080c53f2d205c39ab18df",
        "text_encoder_2/config.json": "786ac791f8ae2168eca583978d89e97b704579e4873a2ca36e2d8b5af561f625",
        "text_encoder_2/model.safetensors": "1669a15b906d7a8cc7e919fa44769750e612fe580e3d8ceed60acbc212aea1ca",
        "tokenizer/merges.txt": "9fd691f7c8039210e0fced15865466c65820d09b63988b0174bfe25de299051a",
        "tokenizer/special_tokens_map.json": "c4864a9376a8401918425bed71fc14fc0e81f9b59ec45c1cf96cccb2df508eac",
        "tokenizer/tokenizer_config.json": "7eb36a76a02551ce8583dbee08d062e672997a5fe1db82ebc642d88c7e79cc96",
        "tokenizer/vocab.json": "e089ad92ba36837a0d31433e555c8f45fe601ab5c221d4f607ded32d9f7a4349",
        "tokenizer_2/merges.txt": "9fd691f7c8039210e0fced15865466c65820d09b63988b0174bfe25de299051a",
        "tokenizer_2/special_tokens_map.json": "f118ab3a983206e4f32583448de6bd6aae4ee21869135cef1f5848a753cdaab6",
        "tokenizer_2/tokenizer_config.json": "516314ccab66918d7cb647480ac27abd3520d14e1e5825aac99f50c851c16071",
        "tokenizer_2/vocab.json": "e089ad92ba36837a0d31433e555c8f45fe601ab5c221d4f607ded32d9f7a4349",
        "unet/config.json": "bc592d0b27ebb7eae3891d714a63b4866e25d18a9086197a0be0db7b2b095ebf",
        "unet/diffusion_pytorch_model.safetensors": "3e16857a3a195315e01b47d8b76b7e932856cc71e9b5812c03f891de98551743",
        "vae/config.json": "c766e609678a4d4de02cd678277a955ba1e5fa1a85b429312e6023aea06ffc11",
        "vae/diffusion_pytorch_model.safetensors": "6353737672c94b96174cb590f711eac6edf2fcce5b6e91aa9d73c5adc589ee48",
    }),
    "h94/IP-Adapter": ("018e402774aeeddd60609b4ecdb7e298259dc729", {
        "models/image_encoder/config.json": "625d37b31afbf2f0792a87846b3654ee23f20568409e35b78a1f795b04e1a7a1",
        "models/image_encoder/model.safetensors": "6ca9667da1ca9e0b0f75e46bb030f7e011f44f86cbfb8d5a36590fcd7507b030",
        "sdxl_models/ip-adapter-plus-face_sdxl_vit-h.safetensors": "677ad8860204f7d0bfba12d29e6c31ded9beefdf3e4bbd102518357d31a292c1",
    }),
}


def verify_files(folder: Path, pins: dict[str, str]) -> list[str]:
    """Problems with `folder` against `pins` (relative path -> sha256): every
    pinned file must exist and match. Empty list = verified."""
    problems = []
    for rel, want in sorted(pins.items()):
        p = Path(folder) / rel
        if not p.is_file():
            problems.append(f"missing {rel}")
        elif sha256_file(p) != want:
            problems.append(f"sha256 mismatch: {rel}")
    return problems


def pinned_snapshot(repo: str, files: list[str] | None = None, pins: dict | None = None) -> Path:
    """Download (or find in the cache) only the pinned files of `repo` at the
    pinned revision, verify every hash and return the local snapshot folder.
    Loaders then read that folder, never the repo name, so nothing unpinned
    is fetched or loaded. Raises ValueError on any mismatch."""
    from huggingface_hub import hf_hub_download
    revision, all_pins = (pins or HF_PINS)[repo]
    want = {f: all_pins[f] for f in (files or all_pins)}
    folder = None
    for rel in want:
        path = Path(hf_hub_download(repo, rel, revision=revision))
        folder = Path(str(path)[: -len(rel)]) if folder is None else folder
    problems = verify_files(folder, want)
    if problems:
        raise ValueError(f"{repo}@{revision}: " + "; ".join(problems))
    return folder


def detect_face(rgb: np.ndarray, cascade: Path) -> Box | None:
    """The largest anime face found by lbpcascade_animeface (OpenCV). The
    cascade file's hash is checked first."""
    got = sha256_file(cascade)
    if got != ANIMEFACE_SHA256:
        raise ValueError(f"{cascade}: sha256 {got} does not match the pinned {ANIMEFACE_SHA256}")
    import cv2
    gray = cv2.equalizeHist(cv2.cvtColor(rgb[:, :, :3], cv2.COLOR_RGB2GRAY))
    det = cv2.CascadeClassifier(str(cascade))
    side = min(gray.shape)
    faces = det.detectMultiScale(gray, scaleFactor=1.05, minNeighbors=5, minSize=(side // 10, side // 10))
    if len(faces) == 0:
        return None
    x, y, w, h = max(faces, key=lambda f: f[2] * f[3])
    return Box(int(x), int(y), int(w), int(h))


# ---------------------------------------------------------------- images

def load_rgba(path: Path) -> np.ndarray:
    with Image.open(path) as im:
        return np.array(im.convert("RGBA"))


def save_png(arr: np.ndarray, path: Path, quantize: bool = False) -> int:
    path.parent.mkdir(parents=True, exist_ok=True)
    im = Image.fromarray(arr, "RGBA")
    if quantize:
        im = im.quantize(256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE)
    im.save(path, optimize=True)
    return path.stat().st_size


def matte_white(rgb: np.ndarray, tolerance: int = 18) -> np.ndarray:
    """RGBA from an RGB image on a plain light background: the background is the
    near-white region connected to the border (flood fill), so white inside the
    character (eyes, clothes) stays opaque. For a stand-in on a white background;
    real art uses BiRefNet or rembg (art/PIPELINE.md)."""
    h, w = rgb.shape[:2]
    near = (255 - rgb[:, :, :3].astype(np.int16)).max(axis=2) <= tolerance
    bg = np.zeros((h, w), bool)
    stack = [(y, x) for x in range(w) for y in (0, h - 1)] + [(y, x) for y in range(h) for x in (0, w - 1)]
    while stack:
        y, x = stack.pop()
        if 0 <= y < h and 0 <= x < w and near[y, x] and not bg[y, x]:
            bg[y, x] = True
            stack.extend(((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)))
    out = np.dstack([rgb[:, :, :3], np.where(bg, 0, 255).astype(np.uint8)])
    return out


def resize(arr: np.ndarray, size: tuple[int, int]) -> np.ndarray:
    """Lanczos resize of an RGBA image with premultiplied alpha (no dark fringes)."""
    a = arr[:, :, 3:4].astype(np.float64) / 255
    pm = np.dstack([arr[:, :, :3] * a, arr[:, :, 3:4]]).astype(np.float32)
    chans = [np.array(Image.fromarray(pm[:, :, c], "F").resize(size, Image.LANCZOS)) for c in range(4)]
    out = np.dstack(chans)
    alpha = np.clip(out[:, :, 3], 0, 255)
    rgb = np.where(alpha[..., None] > 0, out[:, :, :3] / np.maximum(alpha[..., None], 1e-6) * 255, 0)
    return np.dstack([np.clip(np.rint(rgb), 0, 255), np.rint(alpha)]).astype(np.uint8)


def crop(arr: np.ndarray, box: Box) -> np.ndarray:
    """Crop with transparent padding where the box leaves the image."""
    h, w = arr.shape[:2]
    out = np.zeros((box.h, box.w, 4), np.uint8)
    c = box.clamp(w, h)
    if c.w and c.h:
        out[c.y - box.y:c.y2 - box.y, c.x - box.x:c.x2 - box.x] = arr[c.y:c.y2, c.x:c.x2]
    return out


# ---------------------------------------------------------------- patches

@dataclass
class Patch:
    """An RGBA patch pasted over the base at (x, y). Its alpha is the feathered mask."""
    rgba: np.ndarray
    x: int
    y: int

    @property
    def box(self) -> Box:
        return Box(self.x, self.y, self.rgba.shape[1], self.rgba.shape[0])


def make_patch(edited: np.ndarray, mask: np.ndarray, pad: int = 1) -> Patch | None:
    """Cut a patch from an edited full-size image: its pixels where mask > 0,
    alpha = mask x the edited alpha, trimmed to the mask's bounding box."""
    a = np.rint(np.clip(mask, 0, 1) * 255).astype(np.uint8)
    ys, xs = np.nonzero(a)
    if len(xs) == 0:
        return None
    h, w = a.shape
    box = Box(int(xs.min()), int(ys.min()), int(xs.max() - xs.min() + 1),
              int(ys.max() - ys.min() + 1)).pad(pad).clamp(w, h)
    rgba = edited[box.y:box.y2, box.x:box.x2].copy()
    sub = a[box.y:box.y2, box.x:box.x2].astype(np.uint16)
    rgba[:, :, 3] = (sub * rgba[:, :, 3].astype(np.uint16) + 127) // 255
    rgba[rgba[:, :, 3] == 0] = 0
    return Patch(rgba, box.x, box.y)


def composite(base: np.ndarray, patches: list[Patch]) -> np.ndarray:
    """Paste patches over the base in order ("over" operator). Where a patch's
    alpha is 0 the base pixel is kept bit for bit."""
    out = base.copy()
    H, W = base.shape[:2]
    for p in patches:
        b = p.box.clamp(W, H)
        if not (b.w and b.h):
            continue
        src = p.rgba[b.y - p.y:b.y2 - p.y, b.x - p.x:b.x2 - p.x].astype(np.float64)
        dst = out[b.y:b.y2, b.x:b.x2].astype(np.float64)
        sa = src[:, :, 3:4] / 255
        da = dst[:, :, 3:4] / 255
        oa = sa + da * (1 - sa)
        rgb = np.where(oa > 0, (src[:, :, :3] * sa + dst[:, :, :3] * da * (1 - sa)) / np.maximum(oa, 1e-9), 0)
        blended = np.dstack([rgb, oa * 255])
        keep = src[:, :, 3:4] == 0
        out[b.y:b.y2, b.x:b.x2] = np.where(keep, dst, np.clip(np.rint(blended), 0, 255)).astype(np.uint8)
    return out


def mask_union(shape: tuple[int, int], patches: list[Patch]) -> np.ndarray:
    m = np.zeros(shape, bool)
    for p in patches:
        b = p.box.clamp(shape[1], shape[0])
        m[b.y:b.y2, b.x:b.x2] |= p.rgba[b.y - p.y:b.y2 - p.y, b.x - p.x:b.x2 - p.x, 3] > 0
    return m


# ---------------------------------------------------------------- measures

def luminance(arr: np.ndarray) -> np.ndarray:
    a = arr.astype(np.float64)
    return 0.299 * a[:, :, 0] + 0.587 * a[:, :, 1] + 0.114 * a[:, :, 2]


def gradient_magnitude(gray: np.ndarray) -> np.ndarray:
    """Sobel gradient magnitude (edge pixels replicated)."""
    g = np.pad(gray, 1, mode="edge")
    gx = (g[:-2, 2:] + 2 * g[1:-1, 2:] + g[2:, 2:]) - (g[:-2, :-2] + 2 * g[1:-1, :-2] + g[2:, :-2])
    gy = (g[2:, :-2] + 2 * g[2:, 1:-1] + g[2:, 2:]) - (g[:-2, :-2] + 2 * g[:-2, 1:-1] + g[:-2, 2:])
    return np.hypot(gx, gy)


def pixels_changed_outside(base: np.ndarray, frame: np.ndarray, patches: list[Patch]) -> int:
    """How many pixels differ from the base outside every patch's mask (judge: 0)."""
    outside = ~mask_union(base.shape[:2], patches)
    return int((base != frame).any(axis=2)[outside].sum())


def border_band(patch: Patch, shape: tuple[int, int], width: int = 2) -> np.ndarray:
    """Pixels on the edge of a patch's mask: its feathered pixels (0 < alpha < 255)
    plus `width` px of the base just outside it."""
    m = mask_union(shape, [patch])
    grown = m.copy()
    for _ in range(width):
        g = grown.copy()
        g[1:] |= grown[:-1]
        g[:-1] |= grown[1:]
        g[:, 1:] |= grown[:, :-1]
        g[:, :-1] |= grown[:, 1:]
        grown = g
    soft = np.zeros(shape, bool)
    b = patch.box.clamp(shape[1], shape[0])
    a = patch.rgba[b.y - patch.y:b.y2 - patch.y, b.x - patch.x:b.x2 - patch.x, 3]
    soft[b.y:b.y2, b.x:b.x2] = (a > 0) & (a < 255)
    return soft | (grown & ~m)


def seam_ratio(base: np.ndarray, frame: np.ndarray, patch: Patch) -> float:
    """Gradient energy on the patch's border band in the composite, over the same
    band in the base. 1.0 = the seam adds no edge; a visible seam pushes it up
    (judge: at most SEAM_MAX_RATIO)."""
    band = border_band(patch, base.shape[:2])
    if not band.any():
        return 1.0
    e_frame = float(gradient_magnitude(luminance(frame))[band].mean())
    e_base = float(gradient_magnitude(luminance(base))[band].mean())
    return e_frame / max(e_base, 1.0)


def skin_tone(arr: np.ndarray, box: Box) -> np.ndarray:
    """Median colour of a strip just below a box (the cheek under an eye)."""
    h, w = arr.shape[:2]
    strip = Box(box.x + box.w // 4, box.y2 + max(1, box.h // 6), max(1, box.w // 2),
                max(2, box.h // 4)).clamp(w, h)
    px = arr[strip.y:strip.y2, strip.x:strip.x2, :3].reshape(-1, 3)
    return np.median(px, axis=0) if len(px) else np.array([255, 224, 210])


def hair_tone(arr: np.ndarray, eye: Ellipse) -> np.ndarray:
    """Median colour of a strip above an eye (bangs, or forehead skin)."""
    b = Box(round(eye.cx - eye.rx * 0.6), round(eye.cy - eye.ry * 1.6), max(1, round(eye.rx * 1.2)),
            max(2, round(eye.ry * 0.5))).clamp(arr.shape[1], arr.shape[0])
    px = arr[b.y:b.y2, b.x:b.x2, :3].reshape(-1, 3)
    return np.median(px, axis=0) if len(px) else np.array([0, 0, 0])


def eye_pixels(arr: np.ndarray, eye: Ellipse, distance: float = 40.0) -> np.ndarray:
    """The eye's own pixels: inside its ellipse, opaque, and neither skin (the cheek
    tone below) nor hair (the tone above, so bangs over the eye don't count)."""
    x = arr[:, :, :3].astype(np.float64)
    skin, hair = skin_tone(arr, eye.box()), hair_tone(arr, eye)
    inside = ellipse_mask(arr.shape[:2], [eye], 1e-6) > 0
    return (inside & (arr[:, :, 3] > 0) & (np.linalg.norm(x - skin, axis=2) > distance)
            & (np.linalg.norm(x - hair, axis=2) > distance))


def eye_openness(open_img: np.ndarray, frame: np.ndarray, eye: Ellipse, distance: float = 40.0) -> float:
    """How much of the open eye is still there: the fraction of the open eye's own
    pixels (eye_pixels) whose colour in `frame` is within `distance` of the open
    image's. 1.0 = unchanged; a closed eye has lost its iris and white
    (judge: at most CLOSED_EYE_MAX_RATIO). It says the open eye is gone, not that
    a good closed eye replaced it: an erased eye scores low too, so the one
    preview still gets a human look (D-27).

    Chosen after trying plain non-skin pixel counts and run lengths on the
    stand-in: lash thickness and bangs made those score a drawn closed eye 0.6-0.8."""
    s = eye_pixels(open_img, eye, distance)
    if not s.any():
        return 1.0
    same = np.linalg.norm(frame[:, :, :3].astype(np.float64) - open_img[:, :, :3], axis=2) < distance
    return float((same & s).sum() / s.sum())


def laplacian_variance(arr: np.ndarray, box: Box | None = None) -> float:
    """Sharpness: variance of the 4-neighbour Laplacian of the luminance."""
    g = luminance(arr if box is None else crop(arr, box))
    lap = g[1:-1, :-2] + g[1:-1, 2:] + g[:-2, 1:-1] + g[2:, 1:-1] - 4 * g[1:-1, 1:-1]
    return float(lap.var())


def drift_outside(base: np.ndarray, frame: np.ndarray, face: Box) -> float:
    """Mean absolute difference (0-255) between two frames outside the face box,
    over pixels opaque in either. Layers: 0 by construction. Pose: the model
    redraws the whole picture, so it can move hair and body."""
    m = (base[:, :, 3] > 0) | (frame[:, :, 3] > 0)
    f = face.clamp(base.shape[1], base.shape[0])
    m[f.y:f.y2, f.x:f.x2] = False
    if not m.any():
        return 0.0
    return float(np.abs(base.astype(np.int16) - frame.astype(np.int16))[m].mean())


# ---------------------------------------------------------------- framing

PORTRAIT_SCALE = 1.7   # portrait side / face box side
PORTRAIT_TOP = 0.25    # room above the face box (hair), in face widths


def portrait_box(face: Box) -> Box:
    """The square shown on the Watch and iPhone: head and shoulders. Side 1.7x the
    face box, centred on it horizontally, starting a quarter face above it."""
    side = round(PORTRAIT_SCALE * face.w)
    return Box(round(face.cx - side / 2), round(face.y - PORTRAIT_TOP * face.w), side, side)


def face_in_portrait(side: int) -> Box:
    """Where portrait_box() puts the face box on a side x side canvas."""
    fw = side / PORTRAIT_SCALE
    return Box.around((side - fw) / 2, PORTRAIT_TOP * fw, (side + fw) / 2, PORTRAIT_TOP * fw + fw)


# Talking Head Anime 3 input: 512x512 RGBA, transparent background, the face in
# the 192x192 box at (160, 32) that its face morpher redraws. The face box
# (hairline to chin) is scaled onto the 128x128 box at (192, 64) that THA3's
# eyebrow decomposer reads, inside the face morpher's box.
THA_SIZE = 512
THA_FACE_WIDTH = 128
THA_FACE_CENTER = (256.0, 128.0)


@dataclass(frozen=True)
class Framing:
    scale: float
    dx: float
    dy: float

    def to_dict(self) -> dict:
        return {"scale": self.scale, "dx": self.dx, "dy": self.dy}


def tha_framing(face: Box) -> Framing:
    s = THA_FACE_WIDTH / face.w
    return Framing(s, THA_FACE_CENTER[0] - face.cx * s, THA_FACE_CENTER[1] - face.cy * s)


def apply_framing(arr: np.ndarray, fr: Framing, size: int = THA_SIZE) -> np.ndarray:
    """Scale and shift an RGBA image onto a size x size transparent canvas."""
    h, w = arr.shape[:2]
    sw, sh = max(1, round(w * fr.scale)), max(1, round(h * fr.scale))
    scaled = resize(arr, (sw, sh))
    out = np.zeros((size, size, 4), np.uint8)
    x, y = round(fr.dx), round(fr.dy)
    src = Box(-x, -y, size, size)
    return np.maximum(out, crop(scaled, src))


# ---------------------------------------------------------------- export

@dataclass
class AliveSet:
    """Everything one method made, at its working resolution."""
    method: str                                   # "layers" | "pose"
    base: np.ndarray                              # RGBA, working resolution
    face: Box                                     # in working px
    states: dict[str, dict[str, Patch | None]]    # layer -> state -> patch (None = the base shows it)
    sequences: dict[str, dict] | None = None      # name -> {"fps", "loop", "frames": [Patch | None], "head"?: [dict]}
    credits: list[str] | None = None
    timing: dict | None = None                    # seconds, measured by the tool


def _scale_patch(patch: Patch, base_full: np.ndarray, crop_box: Box, side: int,
                 base_t: np.ndarray) -> Patch | None:
    """A full-resolution patch brought to a target, so that drawing it once over
    `base_t` gives the full-size composite cropped and resized (the frame the
    judges measured).

    The patch layer itself is resized (premultiplied), so its alpha is the resized
    mask, applied once. Resizing a blend is not quite the blend of the resized
    parts, so where that leaves a pixel more than 1/255 off the resized frame and
    both base and frame are opaque there, the patch pixel is solved from the frame:
    colour = base + (frame - base) / alpha, with alpha raised just enough to keep
    the colour in range (also in the three px around the resized mask that the
    resize filter reaches). Everywhere else the patch is transparent."""
    b = patch.box.clamp(base_full.shape[1], base_full.shape[0])
    if not (b.w and b.h):
        return None
    layer = np.zeros_like(base_full)
    layer[b.y:b.y2, b.x:b.x2] = patch.rgba[b.y - patch.y:b.y2 - patch.y, b.x - patch.x:b.x2 - patch.x]
    layer_t = resize(crop(layer, crop_box), (side, side))
    alpha = layer_t[:, :, 3]
    ys, xs = np.nonzero(alpha)
    if len(xs) == 0:
        return None
    # Three px wider than the resized mask: the resize filter's reach, where the frame can still differ.
    box = Box(int(xs.min()), int(ys.min()), int(xs.max() - xs.min() + 1),
              int(ys.max() - ys.min() + 1)).pad(3).clamp(side, side)
    out = layer_t[box.y:box.y2, box.x:box.x2].copy()
    out[out[:, :, 3] == 0] = 0
    natural = Patch(out, box.x, box.y)
    frame_t = resize(crop(composite(base_full, [patch]), crop_box), (side, side))
    sub_frame = frame_t[box.y:box.y2, box.x:box.x2].astype(np.float64)
    sub_base = base_t[box.y:box.y2, box.x:box.x2].astype(np.float64)
    drawn = composite(base_t, [natural])[box.y:box.y2, box.x:box.x2].astype(np.float64)
    off = np.abs(drawn - sub_frame).max(axis=2) > 1
    solve = off & (sub_frame[:, :, 3] == 255) & (sub_base[:, :, 3] == 255)
    if solve.any():
        d = sub_frame[:, :, :3] - sub_base[:, :, :3]
        room = np.where(d > 0, 255 - sub_base[:, :, :3], sub_base[:, :, :3])    # how far the colour can go
        need = np.ceil(255 * np.abs(d) / np.maximum(room, 1e-9)).max(axis=2)    # the alpha that reaches the frame
        a = np.clip(np.maximum(out[:, :, 3], need), 1, 255)
        rgb = np.clip(np.rint(sub_base[:, :, :3] + d * 255 / a[..., None]), 0, 255)
        solved = np.dstack([rgb, a]).astype(np.uint8)
        out[solve] = solved[solve]
    return Patch(out, box.x, box.y)


def _face_on_target(face: Box, crop_box: Box, side: int) -> Box:
    """The face box (hairline to chin, ear to ear) in a target's canvas px."""
    s = side / crop_box.w
    return Box.around((face.x - crop_box.x) * s, (face.y - crop_box.y) * s,
                      (face.x2 - crop_box.x) * s, (face.y2 - crop_box.y) * s).clamp(side, side)


def export(alive: AliveSet, out_dir: Path, targets: dict[str, int] = TARGETS,
           quantize_watch: bool = False, watch_sequences: bool = False) -> dict[str, dict]:
    """Write one folder per target: manifest.json, base.png and the patches.
    Sequences go to the iPhone only unless `watch_sequences` (on the Watch the
    runtime breathes and sways the whole drawing; frames cost too many bytes).
    Returns the manifests."""
    crop_box = portrait_box(alive.face)
    manifests = {}
    for target, side in targets.items():
        tdir = out_dir / target
        tdir.mkdir(parents=True, exist_ok=True)
        q = quantize_watch and target.startswith("watch")
        base_t = resize(crop(alive.base, crop_box), (side, side))
        total = save_png(base_t, tdir / "base.png", q)
        layers = {}
        for layer in LAYER_ORDER:
            states = alive.states.get(layer)
            if not states:
                continue
            entry = {"default": LAYER_DEFAULTS[layer], "states": {}}
            for state, patch in states.items():
                p = _scale_patch(patch, alive.base, crop_box, side, base_t) if patch is not None else None
                if p is None:
                    entry["states"][state] = {"file": None}
                    continue
                name = f"{layer}_{state}.png"
                total += save_png(p.rgba, tdir / name, q)
                entry["states"][state] = {"file": name, **p.box.to_dict()}
            layers[layer] = entry
        m = {"schema": SCHEMA, "target": target, "method": alive.method,
             "canvas": {"width": side, "height": side}, "base": "base.png",
             "pivot": {"x": 0.5, "y": 0.92},
             "regions": {"face": _face_on_target(alive.face, crop_box, side).to_dict()}, "layers": layers,
             "emotions": {k: {l: s for l, s in v.items() if s in layers.get(l, {}).get("states", {})}
                          for k, v in EMOTIONS.items()}}
        if alive.sequences and (watch_sequences or not target.startswith("watch")):
            seqs = {}
            for name, seq in alive.sequences.items():
                frames = []
                heads = seq.get("head") or [None] * len(seq["frames"])
                for i, (patch, head) in enumerate(zip(seq["frames"], heads)):
                    p = _scale_patch(patch, alive.base, crop_box, side, base_t) if patch is not None else None
                    if p is None:
                        frame = {"file": None}
                    else:
                        fname = f"seq_{name}_{i:02d}.png"
                        total += save_png(p.rgba, tdir / fname, q)
                        frame = {"file": fname, **p.box.to_dict()}
                    if head is not None:
                        frame["head"] = {k: round(float(head[k]), 4) for k in HEAD_AXES}
                    frames.append(frame)
                seqs[name] = {"fps": seq["fps"], "loop": seq["loop"], "frames": frames}
            m["sequences"] = seqs
        m["bytes_total"] = total
        m["budget_bytes"] = WATCH_BUDGET_BYTES if target.startswith("watch") else None
        m["credits"] = alive.credits or []
        (tdir / "manifest.json").write_text(json.dumps(m, indent=2) + "\n", encoding="utf-8")
        manifests[target] = m
    return manifests


# ---------------------------------------------------------------- manifest

def validate_manifest(m: dict, folder: Path | None = None) -> list[str]:
    """Check a manifest against art/MANIFEST.md. With `folder`, also check every
    file exists, has the stated size and lies inside the canvas."""
    p = []
    if m.get("schema") != SCHEMA:
        return [f"schema is {m.get('schema')!r}, want {SCHEMA!r}"]
    if m.get("method") not in ("layers", "pose"):
        p.append(f"method {m.get('method')!r}")
    canvas = m.get("canvas") or {}
    cw, ch = canvas.get("width"), canvas.get("height")
    if not (isinstance(cw, int) and isinstance(ch, int) and cw > 0 and ch > 0):
        return p + ["canvas needs positive integer width and height"]
    if m.get("target") in TARGETS and TARGETS[m["target"]] != cw:
        p.append(f"target {m['target']} wants a {TARGETS[m['target']]} px canvas, got {cw}")
    face = (m.get("regions") or {}).get("face")
    if face is not None:
        try:
            fb = Box.from_dict(face)
            if fb.x < 0 or fb.y < 0 or fb.x2 > cw or fb.y2 > ch or fb.w <= 0 or fb.h <= 0:
                p.append(f"regions.face: {fb} leaves the {cw}x{ch} canvas")
        except (KeyError, TypeError, ValueError):
            p.append("regions.face: needs x, y, width, height")
    piv = m.get("pivot") or {}
    if not all(isinstance(piv.get(k), (int, float)) and 0 <= piv[k] <= 1 for k in ("x", "y")):
        p.append("pivot x and y must be in [0, 1]")

    def check_patch(where: str, e: dict) -> None:
        if e.get("file") is None:
            return
        try:
            b = Box.from_dict(e)
        except (KeyError, TypeError, ValueError):
            p.append(f"{where}: needs x, y, width, height")
            return
        if b.x < 0 or b.y < 0 or b.x2 > cw or b.y2 > ch or b.w <= 0 or b.h <= 0:
            p.append(f"{where}: {b} leaves the {cw}x{ch} canvas")
        if folder is not None:
            f = folder / e["file"]
            if not f.is_file():
                p.append(f"{where}: {e['file']} not found")
            else:
                with Image.open(f) as im:
                    if im.size != (b.w, b.h):
                        p.append(f"{where}: {e['file']} is {im.size}, manifest says {(b.w, b.h)}")

    if folder is not None:
        f = folder / str(m.get("base"))
        if not f.is_file():
            p.append(f"base {m.get('base')} not found")
        else:
            with Image.open(f) as im:
                if im.size != (cw, ch):
                    p.append(f"base is {im.size}, canvas is {(cw, ch)}")
    layers = m.get("layers") or {}
    for layer, entry in layers.items():
        if layer not in LAYER_STATES:
            p.append(f"unknown layer {layer!r}")
            continue
        states = entry.get("states") or {}
        for s in states:
            if s not in LAYER_STATES[layer]:
                p.append(f"{layer}: unknown state {s!r}")
        d = entry.get("default")
        if d is not None and d not in states:
            p.append(f"{layer}: default {d!r} is not one of its states")
        for s, e in states.items():
            check_patch(f"{layer}.{s}", e)
    for layer, needed in REQUIRED_STATES.items():
        if layer not in layers:
            p.append(f"layer {layer!r} is required")
            continue
        for s in needed:
            if s not in (layers[layer].get("states") or {}):
                p.append(f"state {layer}.{s} is required (the runtime blinks and lip-syncs with it)")
    for emo, sel in (m.get("emotions") or {}).items():
        for layer, s in sel.items():
            if layer not in layers or s not in layers[layer].get("states", {}):
                p.append(f"emotion {emo}: {layer}={s!r} is not in the manifest")
    for name, seq in (m.get("sequences") or {}).items():
        if not (isinstance(seq.get("fps"), (int, float)) and seq["fps"] > 0):
            p.append(f"sequence {name}: fps must be positive")
        for i, e in enumerate(seq.get("frames") or []):
            check_patch(f"sequence {name}[{i}]", e)
            head = e.get("head")
            if head is not None and not (isinstance(head, dict) and all(
                    isinstance(head.get(k), (int, float)) and -1 <= head[k] <= 1 for k in HEAD_AXES)):
                p.append(f"sequence {name}[{i}]: head needs yaw, pitch, roll in [-1, 1]")
    budget = m.get("budget_bytes")
    if budget is not None and m.get("bytes_total", 0) >= budget:
        p.append(f"bytes_total {m.get('bytes_total')} is not under the budget {budget}")
    return p


def render_state(folder: Path, selection: dict[str, str | None]) -> np.ndarray:
    """What the runtime draws: base plus the selected state of each layer, in
    LAYER_ORDER, each missing state falling back to its layer default."""
    m = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))
    base = load_rgba(folder / m["base"])
    patches = []
    for layer in LAYER_ORDER:
        entry = m["layers"].get(layer)
        if not entry:
            continue
        state = selection.get(layer, entry["default"])
        e = entry["states"].get(state) if state else None
        if e is None:
            e = entry["states"].get(entry["default"]) if entry["default"] else None
        if e and e.get("file"):
            patches.append(Patch(load_rgba(folder / e["file"]), e["x"], e["y"]))
    return composite(base, patches)


# ---------------------------------------------------------------- compare

def measure(folder: Path) -> dict:
    """Numbers for one exported target folder: size, sharpness, eye closure,
    and drift between sequence frames outside the face."""
    m = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))
    base = load_rgba(folder / m["base"])
    side = m["canvas"]["width"]
    face = face_in_portrait(side)
    out = {"target": m["target"], "method": m["method"], "bytes_total": m["bytes_total"],
           "files": 1 + sum(1 for l in m["layers"].values() for e in l["states"].values() if e.get("file")),
           "sharpness_face": round(laplacian_variance(base, face), 1)}
    eyes = m["layers"]["eyes"]["states"]
    if eyes.get("closed", {}).get("file"):
        r = regions_from_face(face)
        closed = render_state(folder, {"eyes": "closed"})
        out["closed_openness"] = [round(eye_openness(base, closed, el), 3) for el in (r.eye_left, r.eye_right)]
    seqs = m.get("sequences") or {}
    drifts = []
    for seq in seqs.values():
        for e in seq["frames"]:
            if e.get("file"):
                fr = composite(base, [Patch(load_rgba(folder / e["file"]), e["x"], e["y"])])
                drifts.append(drift_outside(base, fr, face))
    out["sequence_drift_outside_face"] = round(max(drifts), 2) if drifts else 0.0
    return out


def compare(dirs: list[Path]) -> list[dict]:
    rows = []
    for d in dirs:
        for f in sorted(d.glob("*/manifest.json")):
            row = measure(f.parent)
            timing = d / "timing.json"
            if timing.is_file():
                row["timing"] = json.loads(timing.read_text(encoding="utf-8"))
            rows.append(row)
    return rows


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    v = sub.add_parser("validate", help="check manifest.json files and their images")
    v.add_argument("manifests", nargs="+", type=Path)
    c = sub.add_parser("compare", help="measure exported sets side by side")
    c.add_argument("dirs", nargs="+", type=Path)
    args = ap.parse_args(argv)
    if args.cmd == "validate":
        bad = 0
        for f in args.manifests:
            probs = validate_manifest(json.loads(f.read_text(encoding="utf-8")), f.parent)
            for msg in probs:
                print(f"FAIL {f}: {msg}")
            bad += bool(probs)
            if not probs:
                print(f"OK {f}")
        return 1 if bad else 0
    print(json.dumps(compare(args.dirs), indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
