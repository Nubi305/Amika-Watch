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
    python art/alive.py group art/out/alive/layers --face 300,180,420,420 \\
        --portrait art/private/hero_rgba.png --head-mask art/private/head_mask.png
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
# Her whole body on the iPhone and the Mac (art/MANIFEST.md "Full body"): a tall canvas this wide, its height from the
# figure's own proportions (full_body_box). Not in TARGETS: a head-and-shoulders portrait has no body to frame.
FULL_TARGETS = {"phone-full": 1080}
ALL_TARGETS = {**TARGETS, **FULL_TARGETS}
FULL_TOP_MARGIN = 0.06         # room above her hair, in figure heights: her head is never cut off, even turned
FULL_BOTTOM_MARGIN = 0.025     # below her feet
FULL_SIDE_MARGIN = 0.06        # each side, in figure widths (at least FULL_SIDE_MIN figure heights)
FULL_SIDE_MIN = 0.04
WAIST_BELOW_FACE = 1.7         # with no skirt mask: the waist this many face heights below the chin
SKIRT_SWAY_DEG = 3.0           # the skirt's turn about its waistband at the body's full skirt swing
SKIRT_SWAY_MAX = 6.0           # the most a manifest may ask for
WATCH_BUDGET_BYTES = 200_000  # spec 4.5 "< 200KB", read as decimal kB; per Watch target (one size ships per device)
# The runtime (AmikaCore AliveManifest.validate) rejects a set without these.
REQUIRED_STATES = (("eyes", "closed"), ("mouth", "a"))

EYE_STATES = ("open", "half", "closed", "happy_closed", "surprised", "look_up")
MOUTH_STATES = ("closed", "a", "i", "u", "e", "o", "smile", "frown")
BROW_STATES = ("raised", "sad")
BLUSH_STATES = ("on",)
LAYER_STATES = {"eyes": EYE_STATES, "mouth": MOUTH_STATES, "brows": BROW_STATES, "blush": BLUSH_STATES}
# Her feelings as a pack draws them (art/MANIFEST.md "Feelings"): name -> the state each layer is drawn in for it. A state
# whose name ends in "closed" is eyes drawn shut: she does not blink over it. AmikaCore PackFeelings.swift reads them.
FEELINGS = {
    "sad": {"eyes": "sad", "brows": "sad", "mouth": "frown"},
    "laugh": {"eyes": "happy_closed", "brows": "raised", "mouth": "laugh", "blush": "on"},
    "tender": {"eyes": "tender", "brows": "tender", "mouth": "tender", "blush": "on"},
    "surprised": {"eyes": "surprised", "brows": "raised", "mouth": "surprised"},
    "shy": {"eyes": "shy", "brows": "shy", "mouth": "shy", "blush": "on"},
    "thinking": {"eyes": "look_up", "brows": "thinking", "mouth": "thinking"},
    "cross": {"eyes": "cross", "brows": "cross", "mouth": "cross"},
}


def drawn_for_a_feeling(layer: str, state: str) -> bool:
    """A state a layer may have beyond LAYER_STATES: one named after a feeling (`shy`, `shy_closed` for shut eyes)."""
    return layer in LAYER_STATES and state.removesuffix("_closed" if layer == "eyes" else "") in FEELINGS


def feelings_of(layers: dict) -> dict[str, dict[str, str]]:
    """The manifest's `feelings`: each feeling whose brows and mouth these layers have, with the states they have of it.
    One without them is left out: the runtime then shows the nearest it has."""
    def has(layer: str, state: str) -> bool:
        return state in (layers.get(layer, {}).get("states") or {})
    return {name: {la: s for la, s in row.items() if has(la, s)} for name, row in FEELINGS.items()
            if has("brows", row["brows"]) and has("mouth", row["mouth"])}


LAYER_ORDER = ("eyes", "brows", "mouth", "blush")  # composite order over the base
LAYER_DEFAULTS = {"eyes": "open", "mouth": "closed", "brows": None, "blush": None}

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
    """An ellipse around a box, scaled by `margin`. The box corners lie at
    normalised radius 1.2 / margin: inside the ellipse only for margin > 1.2, and
    at full mask strength only when 1.2 / margin <= 1 - feather. Below that the
    corners get a weak or zero mask (wanted for the feature masks, which follow
    the eye or mouth rather than its box); use ellipse_holding_box to keep them."""
    return Ellipse(box.cx, box.cy, box.w / 2 * math.sqrt(2) * margin / 1.2,
                   box.h / 2 * math.sqrt(2) * margin / 1.2)


def ellipse_holding_box(box: Box, feather: float) -> Ellipse:
    """The smallest axis-aligned ellipse whose fully opaque core (radius
    1 - feather, see ellipse_mask) holds the whole box, corners included."""
    k = math.sqrt(2) / (1 - feather)
    return Ellipse(box.cx, box.cy, box.w / 2 * k, box.h / 2 * k)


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


def resize(arr: np.ndarray, size: tuple[int, int], box: tuple[float, float, float, float] | None = None) -> np.ndarray:
    """Lanczos resize of an RGBA image with premultiplied alpha (no dark fringes).
    `box` (x0, y0, x1, y1, may be fractional) resizes that part of the image only."""
    a = arr[:, :, 3:4].astype(np.float64) / 255
    pm = np.dstack([arr[:, :, :3] * a, arr[:, :, 3:4]]).astype(np.float32)
    chans = [np.array(Image.fromarray(pm[:, :, c], "F").resize(size, Image.LANCZOS, box=box)) for c in range(4)]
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


def solve_over(frame: np.ndarray, under: np.ndarray, alpha: np.ndarray) -> np.ndarray:
    """The RGBA layer that, drawn once over `under`, gives `frame`: its alpha is
    `alpha` (float, [0, 1]), raised just enough where it is too thin to carry the
    change (changes of 2 levels or less are filter noise and are left alone); its
    colour is solved for that alpha."""
    a = alpha[..., None].astype(np.float64)
    fa = frame[:, :, 3:4].astype(np.float64) / 255
    ba = under[:, :, 3:4].astype(np.float64) / 255
    f_pm = frame[:, :, :3] * fa
    b_pm = under[:, :, :3] * ba
    with np.errstate(divide="ignore", invalid="ignore"):
        need = np.maximum(np.where(b_pm > 0, 1 - f_pm / b_pm, 0),
                          np.where(b_pm < 255, (f_pm - b_pm) / (255 - b_pm), 0))
    need = np.where(np.abs(f_pm - b_pm) > 2, need, 0).max(axis=2, keepdims=True)
    a = np.maximum(a, np.clip(np.ceil(need * 255) / 255, 0, 1))
    p_pm = np.clip(f_pm - b_pm * (1 - a), 0, 255 * a)
    rgb = np.where(a > 0, p_pm / np.maximum(a, 1e-9), 0)
    sub = np.dstack([np.clip(np.rint(rgb), 0, 255), np.rint(a * 255)]).astype(np.uint8)
    sub[sub[:, :, 3] == 0] = 0
    return sub


def _scale_patch(patch: Patch, base_full: np.ndarray, crop_box: Box, side,
                 base_t: np.ndarray) -> Patch | None:
    """A full-resolution patch brought to a target by resizing the patch layer
    itself: the patch alone on a transparent full-size canvas, cropped, resized
    with premultiplied alpha, then drawn once over the target's base. Its alpha
    is the patch's own (already feathered) alpha, never multiplied again."""
    # base_t is resize(crop(base_full, crop_box)), as export() writes it.
    tw, th = _wh(side)
    s = tw / crop_box.w
    layer = np.zeros(base_full.shape[:2] + (4,), np.uint8)
    b = patch.box.clamp(base_full.shape[1], base_full.shape[0])
    if not (b.w and b.h):
        return None
    layer[b.y:b.y2, b.x:b.x2] = patch.rgba[b.y - patch.y:b.y2 - patch.y, b.x - patch.x:b.x2 - patch.x]
    # Only the patch's footprint (plus the filter's reach) is resized.
    reach = int(np.ceil(3 / min(s, 1.0))) + 1
    fb = Box.around(b.x - reach, b.y - reach, b.x2 + reach, b.y2 + reach)
    fb = Box.around(max(fb.x, crop_box.x), max(fb.y, crop_box.y),
                    min(fb.x2, crop_box.x2), min(fb.y2, crop_box.y2))
    if not (fb.w > 0 and fb.h > 0):
        return None
    layer_t = resize(crop(layer, crop_box), (tw, th))
    bt = Box.around((fb.x - crop_box.x) * s - 1, (fb.y - crop_box.y) * s - 1,
                    (fb.x2 - crop_box.x) * s + 1, (fb.y2 - crop_box.y) * s + 1).clamp(tw, th)
    if not (bt.w and bt.h):
        return None
    # Alpha is the resized layer's. The colour is solved so that the patch drawn
    # once over the target base gives the full-size composite cropped and
    # resized: resizing the layer and the base apart would leave up to ~10 % error
    # on high-contrast edges.
    frame_t = resize(crop(composite(base_full, [patch]), crop_box), (tw, th))
    sub = solve_over(frame_t[bt.y:bt.y2, bt.x:bt.x2], base_t[bt.y:bt.y2, bt.x:bt.x2],
                     layer_t[bt.y:bt.y2, bt.x:bt.x2, 3].astype(np.float64) / 255)
    ys, xs = np.nonzero(sub[:, :, 3])
    if len(xs) == 0:
        return None
    x0, x1, y0, y1 = int(xs.min()), int(xs.max()) + 1, int(ys.min()), int(ys.max()) + 1
    return Patch(sub[y0:y1, x0:x1].copy(), bt.x + x0, bt.y + y0)


def _wh(side) -> tuple[int, int]:
    """A target's canvas (width, height): a side for the square targets, or (width, height) for a tall one."""
    return (side, side) if isinstance(side, int) else (int(side[0]), int(side[1]))


def _face_on_target(face: Box, crop_box: Box, side) -> Box:
    """The face box (hairline to chin, ear to ear) in a target's canvas px."""
    w, h = _wh(side)
    s = w / crop_box.w
    return Box.around((face.x - crop_box.x) * s, (face.y - crop_box.y) * s,
                      (face.x2 - crop_box.x) * s, (face.y2 - crop_box.y) * s).clamp(w, h)


def full_body_box(base: np.ndarray, width: int) -> tuple[Box, int]:
    """The tall frame of her whole body in the source picture, and the canvas height it gives at `width`: the
    figure's opaque box with FULL_TOP_MARGIN above her hair, FULL_BOTTOM_MARGIN below her feet and room at the
    sides. The canvas keeps the figure's aspect (its height from the box), so she is never squashed."""
    ys, xs = np.nonzero(base[:, :, 3] > 8)
    if len(xs) == 0:
        raise ValueError("the picture is empty: no figure to frame")
    x0, x1, y0, y1 = int(xs.min()), int(xs.max()) + 1, int(ys.min()), int(ys.max()) + 1
    fh, fw = y1 - y0, x1 - x0
    side = max(FULL_SIDE_MARGIN * fw, FULL_SIDE_MIN * fh)
    top, bottom = round(y0 - FULL_TOP_MARGIN * fh), round(y1 + FULL_BOTTOM_MARGIN * fh)
    left, right = round((x0 + x1) / 2 - fw / 2 - side), round((x0 + x1) / 2 + fw / 2 + side)
    box = Box(left, top, right - left, bottom - top)
    height = round(width * box.h / box.w)
    # The box's height made to the canvas's aspect exactly (within half a source pixel), so x and y scale alike.
    box = Box(box.x, box.y, box.w, round(height * box.w / width))
    return box, height


def target_frame(target: str, side: int, face: Box, base: np.ndarray) -> tuple[Box, tuple[int, int]]:
    """Where a target's canvas lies in the source picture and its (width, height): head and shoulders for the
    square targets, her whole body for a FULL_TARGETS one."""
    if target in FULL_TARGETS:
        box, height = full_body_box(base, side)
        return box, (side, height)
    return portrait_box(face), (side, side)


def full_body_section(base_t: np.ndarray, face_t: Box, waist_y: float | None = None) -> dict:
    """The manifest's `full_body` (canvas px): the top of her hair, the waist (where breathing stops stretching
    her) and her feet, from the target's own base."""
    ys = np.nonzero((base_t[:, :, 3] > 8).any(axis=1))[0]
    top, feet = int(ys.min()), int(ys.max()) + 1
    waist = waist_y if waist_y is not None else face_t.y2 + WAIST_BELOW_FACE * face_t.h
    waist = float(min(max(waist, face_t.y2 + 1), feet - 1))
    return {"head_top_y": top, "waist_y": round(waist, 2), "feet_y": feet}


def export(alive: AliveSet, out_dir: Path, targets: dict[str, int] = TARGETS,
           quantize_watch: bool = False, watch_sequences: bool = False,
           groups: "GroupMasks | None" = None, hair_bands: int = 0,
           waist_y: float | None = None) -> dict[str, dict]:
    """Write one folder per target: manifest.json, base.png and the patches.
    Sequences go to the iPhone only unless `watch_sequences` (on the Watch the
    runtime breathes and sways the whole drawing; frames cost too many bytes).
    With `groups` (masks at the base's size; GroupMasks() cuts the head from the
    face box alone) each target is also cut into body and head groups and its
    patches re-cut against the head (write_groups). A FULL_TARGETS target frames her whole body on a tall canvas
    (full_body_box) and writes `full_body` (`waist_y`, in source px, overrides the waist; else the skirt mask's top,
    else an estimate from the face). Returns the manifests."""
    manifests = {}
    for target, side in targets.items():
        crop_box, size = target_frame(target, side, alive.face, alive.base)
        tw, th = size
        tdir = out_dir / target
        tdir.mkdir(parents=True, exist_ok=True)
        q = quantize_watch and target.startswith("watch")
        base_t = resize(crop(alive.base, crop_box), size)
        total = save_png(base_t, tdir / "base.png", q)
        layers = {}
        for layer in LAYER_ORDER:
            states = alive.states.get(layer)
            if not states:
                continue
            entry = {"default": LAYER_DEFAULTS[layer], "states": {}}
            for state, patch in states.items():
                p = _scale_patch(patch, alive.base, crop_box, size, base_t) if patch is not None else None
                if p is None:
                    entry["states"][state] = {"file": None}
                    continue
                name = f"{layer}_{state}.png"
                total += save_png(p.rgba, tdir / name, q)
                entry["states"][state] = {"file": name, **p.box.to_dict()}
            layers[layer] = entry
        face_t = _face_on_target(alive.face, crop_box, size)
        m = {"schema": SCHEMA, "target": target, "method": alive.method,
             "canvas": {"width": tw, "height": th}, "base": "base.png",
             "pivot": {"x": 0.5, "y": 0.92},
             "regions": {"face": face_t.to_dict()}, "layers": layers,
             "emotions": {k: {l: s for l, s in v.items() if s in layers.get(l, {}).get("states", {})}
                          for k, v in EMOTIONS.items()}}
        if felt := feelings_of(layers):
            m["feelings"] = felt
        if target in FULL_TARGETS:
            s_t = tw / crop_box.w
            waist_t = None
            if waist_y is not None:
                waist_t = (waist_y - crop_box.y) * s_t
            elif groups is not None and groups.skirt is not None:
                rows = np.nonzero((groups.skirt >= 0.5).any(axis=1))[0]
                waist_t = (int(rows.min()) - crop_box.y) * s_t if len(rows) else None
            m["full_body"] = full_body_section(base_t, face_t, waist_t)
            # Breathing in a flat full-body pack (no groups) scales her about her feet, not her chin.
            m["pivot"] = {"x": 0.5, "y": round(m["full_body"]["feet_y"] / th, 4)}
            m["source_box"] = crop_box.to_dict()
        if alive.sequences and (watch_sequences or not target.startswith("watch")):
            seqs = {}
            for name, seq in alive.sequences.items():
                frames = []
                heads = seq.get("head") or [None] * len(seq["frames"])
                for i, (patch, head) in enumerate(zip(seq["frames"], heads)):
                    p = _scale_patch(patch, alive.base, crop_box, size, base_t) if patch is not None else None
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
        if groups is not None:
            margin = group_margin(tw)
            write_groups(tdir, m, _masks_on_target(groups, crop_box, size, margin), q,
                         extended_canvas(alive.base, crop_box, size, base_t, margin), hair_bands)
        manifests[target] = m
    return manifests


# ---------------------------------------------------------------- groups
# The picture in groups (art/MANIFEST.md "Groups"), so the runtime can move her head
# on her shoulders: body (the head cut out and what was behind it filled in), optional
# back hair, head, optional front hair, bottom to top. Drawn in place they give the
# base back (GROUP_REST_LEVELS); the eye and mouth patches are re-cut against the head.

HAIR_BANDS_MAX = 6
# Long hair below the head cut, in bands that follow the head less the further down they hang (hair_band_1 is
# the nearest the head). Drawn under the back hair: the lowest band first.
HAIR_BAND_NAMES = tuple(f"hair_band_{i}" for i in range(1, HAIR_BANDS_MAX + 1))
GROUP_ORDER = ("body", "skirt", *reversed(HAIR_BAND_NAMES), "back_hair", "head", "front_hair")
GROUP_FOLLOW = {"body": 0.0, "skirt": 0.0, "back_hair": 0.7, "head": 1.0, "front_hair": 1.15}   # share of the head's movement
HAIR_BANDS = 0                 # default number of hair bands: none unless asked (they need checking on the art)
HAIR_BANDS_SUGGESTED = 4       # what --hair-bands suggests: follow 0.8, 0.6, 0.4, 0.2
HAIR_BAND_STEP = 0.12          # each band's height below the head cut, in face heights
SOLID_ALPHA = 250              # alpha at or above this is solid: a real soft matte tops out at 254, not 255
BAND_CAP = 0.97                # the cut's soft band never makes the layer solid outside its mask (247 < SOLID_ALPHA)
DROP_LIMIT = 0.02              # a re-cut patch may lose at most this share of its pixels off the solid head
MAX_TURN_DEG = 1.8             # head.max_turn_deg written by default: her head turns at most this far
MAX_TURN_LIMIT = 8.0           # the most a manifest may ask for (AmikaCore HeadMotion.rollLimit)
SEAM_TURN_STEP = 0.1           # seam_turn_limit is rounded down to this, degrees


def hair_band_follow(i: int, n: int) -> float:
    """The share of the head's movement band i of n takes: n=4 gives 0.8, 0.6, 0.4, 0.2."""
    return round(1 - i / (n + 1), 3)
GROUP_REST_LEVELS = 2          # groups drawn in place differ from the base by at most this (of 255)
HEAD_BAND = 0.04               # soft band where the head is cut through the picture (neck, long hair), in face widths
BACK_HAIR_BAND = 0.02
BACK_HAIR_REACH = 0.08         # how far the back hair layer runs on under the head, in face widths
NECK_BELOW_FACE = 0.03         # the neck pivot, below the face box's lower edge, in face heights
JAW_DROP = 0.022               # how far the chin drops at a wide-open mouth, in face heights
GROUP_MARGIN = 0.10            # head and hair layers may reach this far beyond the canvas, in canvas sides: when
#                                the head moves, what the canvas cropped (the top of her hair) comes into view


@dataclass
class GroupMasks:
    """Which pixels move with the head, at the same size as the image they go with.
    Float masks in [0, 1] (0.5 is the edge). `head` None: auto_head_mask()."""
    head: np.ndarray | None = None
    front_hair: np.ndarray | None = None
    back_hair: np.ndarray | None = None
    pivot: tuple[float, float] | None = None      # the neck, image px; default from the face box
    hair: np.ndarray | None = None                # long hair: what of it hangs below the head cut is cut into bands
    skirt: np.ndarray | None = None               # full body: the skirt, a layer that sways about its waistband


def load_mask(path: Path, shape: tuple[int, int]) -> np.ndarray:
    """A mask image as floats in [0, 1]: its alpha if it has any transparency,
    else its brightness (white = the layer). It must be the portrait's size."""
    with Image.open(path) as im:
        arr = np.array(im.convert("RGBA"))
    if arr.shape[:2] != tuple(shape):
        raise ValueError(f"{path.name} is {arr.shape[1]}x{arr.shape[0]}, the portrait is {shape[1]}x{shape[0]}")
    if (arr[:, :, 3] < 255).any():
        return arr[:, :, 3].astype(np.float64) / 255
    return arr[:, :, :3].astype(np.float64).mean(axis=2) / 255


def neck_pivot(face: Box) -> tuple[float, float]:
    """Where the head turns: under the chin, on the face's centre line."""
    return face.cx, face.y2 + NECK_BELOW_FACE * face.h


def auto_head_mask(rgba: np.ndarray, face: Box) -> np.ndarray:
    """A head mask from the face box alone, for a portrait with no mask file:
    everything drawn above the neck line (the face box's lower edge, dipping to
    the pivot under the chin). Hair that hangs below that line stays with the
    shoulders; the soft band of the cut lets it bend there. A drawn mask is better."""
    h, w = rgba.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float64)
    _, py = neck_pivot(face)
    dip = np.clip(1 - np.abs(xx + 0.5 - face.cx) / (0.28 * face.w), 0, 1)
    line = face.y2 - 0.02 * face.h + (py - face.y2 + 0.02 * face.h) * dip * dip * (3 - 2 * dip)
    return ((yy + 0.5 < line) & (rgba[:, :, 3] > 0)).astype(np.float64)


def dilate(mask: np.ndarray, r: int) -> np.ndarray:
    """Boolean mask grown by r px (square neighbourhood)."""
    return box_blur(mask.astype(np.float64), r) > 1e-9 if r > 0 else mask.astype(bool)


def fill_holes(pm: np.ndarray, known: np.ndarray) -> np.ndarray:
    """Fill the unknown pixels of a premultiplied float RGBA image from the known
    ones around them (push-pull over an image pyramid, then smoothed): colours and
    transparency both run on into the hole, so a hole next to shoulders fills with
    shoulder and a hole next to nothing stays empty. Known pixels are returned as given."""
    h, w = known.shape
    if known.all() or not known.any():
        return pm.copy()
    wgt = known.astype(np.float64)
    data = pm * wgt[..., None]
    H2, W2 = (h + 1) // 2, (w + 1) // 2
    dp = np.zeros((H2 * 2, W2 * 2, pm.shape[2]))
    dp[:h, :w] = data
    wp = np.zeros((H2 * 2, W2 * 2))
    wp[:h, :w] = wgt
    dsum = dp.reshape(H2, 2, W2, 2, -1).sum(axis=(1, 3))
    wsum = wp.reshape(H2, 2, W2, 2).sum(axis=(1, 3))
    coarse_known = wsum > 0
    coarse = np.where(coarse_known[..., None], dsum / np.maximum(wsum, 1e-9)[..., None], 0)
    if not coarse_known.all():
        coarse = fill_holes(coarse, coarse_known)
    up = np.repeat(np.repeat(coarse, 2, axis=0), 2, axis=1)[:h, :w]
    out = np.where(known[..., None], pm, up)
    hole = ~known
    for _ in range(4):            # take the blocks out of the upsampled fill
        padded = np.pad(out, ((1, 1), (1, 1), (0, 0)), mode="edge")
        mean = (padded[:-2, 1:-1] + padded[2:, 1:-1] + padded[1:-1, :-2] + padded[1:-1, 2:]) / 4
        out[hole] = mean[hole]
    return out


def _premultiplied(rgba: np.ndarray) -> np.ndarray:
    a = rgba[:, :, 3:4].astype(np.float64) / 255
    return np.dstack([rgba[:, :, :3] * a, rgba[:, :, 3:4].astype(np.float64)])


def _straight(pm: np.ndarray) -> np.ndarray:
    a = np.clip(pm[:, :, 3:4], 0, 255)
    rgb = np.where(a > 0, pm[:, :, :3] / np.maximum(a, 1e-9) * 255, 0)
    out = np.dstack([np.clip(np.rint(rgb), 0, 255), np.rint(a)]).astype(np.uint8)
    out[out[:, :, 3] == 0] = 0
    return out


def solidify(image: np.ndarray) -> tuple[np.ndarray, int]:
    """The image with near-solid alpha made solid: inside the picture (a pixel and
    its four neighbours all at or above SOLID_ALPHA, or the matte's own top when
    that is lower) alpha becomes 255. A real soft matte tops out at 254, and
    nothing would count as solid; the silhouette's own soft edge is left as it is.
    Returns the image and the most any alpha rose (levels of 255)."""
    a = image[:, :, 3]
    top = int(a.max()) if a.size else 255
    threshold = min(SOLID_ALPHA, max(top, 128))
    high = np.pad(a >= threshold, 1, constant_values=False)
    inside = high[1:-1, 1:-1] & high[:-2, 1:-1] & high[2:, 1:-1] & high[1:-1, :-2] & high[1:-1, 2:]
    near = inside & (a < 255)
    if not near.any():
        return image, 0
    out = image.copy()
    out[:, :, 3][near] = 255
    return out, int(255 - a[near].min())


def cut_layer(image: np.ndarray, mask: np.ndarray, band: int, fill: bool = True) -> tuple[np.ndarray, np.ndarray]:
    """Lift a layer out of an RGBA image. Returns (layer, rest), both the image's
    size, with layer over rest == image (to rounding).

    The layer holds the image's own pixels where mask >= 0.99, and the soft-edged
    silhouette pixels touching the mask. A mask's own feather is kept: there the
    layer takes that share of the pixel and the rest keeps the pixel as it was.
    Where the cut runs through the picture (a neck, long hair) the layer's alpha
    also falls off over `band` px outside the mask, never quite solid, and the rest
    keeps those pixels too, so the two bend into each other when the layer moves.
    Only under the layer's solid part is the rest filled in from around it (not
    with fill=False)."""
    alpha = image[:, :, 3].astype(np.float64)
    opaque = image[:, :, 3] == 255      # near-solid inside the picture is made solid first (solidify)
    core = mask >= 0.5
    full = (mask >= 0.99) | (dilate(core, 2) & ~opaque)
    soft = np.clip(mask, 0, 1)
    a = np.where(full, 1.0, soft)
    if band > 0:
        t = np.clip(2 * box_blur(full.astype(np.float64), band), 0, 1)
        a = np.where(full, 1.0, np.maximum(soft, BAND_CAP * t * t * (3 - 2 * t)))
    la = np.rint(alpha * a)
    layer = np.dstack([image[:, :, :3], la]).astype(np.uint8)
    layer[layer[:, :, 3] == 0] = 0
    hole = (la == 255) if fill else np.zeros(la.shape, bool)
    # Outside the hole the rest keeps the image's colour with the alpha that, under the layer, gives the image's.
    ra = np.where(hole, 0.0, (alpha - la) / np.maximum(1 - la / 255, 1e-9))
    rest = np.dstack([image[:, :, :3], np.clip(np.rint(ra), 0, 255)]).astype(np.uint8)
    rest[rest[:, :, 3] == 0] = 0
    if hole.any():
        filled = _straight(fill_holes(_premultiplied(rest), ~hole))
        # The fill's alpha fades from what is drawn to nothing; firm it up, so that close to the shoulders
        # the filled-in part is solid and further up it is gone (a see-through neck would show when she moves).
        fa = np.clip((filled[:, :, 3].astype(np.float64) / 255 - 0.3) / 0.4, 0, 1)
        filled[:, :, 3] = np.rint(fa * fa * (3 - 2 * fa) * 255)
        filled[filled[:, :, 3] == 0] = 0
        rest[hole] = filled[hole]
    return layer, rest


def visible_difference(a: np.ndarray, b: np.ndarray) -> int:
    """The worst channel difference between two RGBA images as they are seen:
    alpha, and colour weighted by alpha (the colour of a transparent pixel does not count)."""
    return int(np.ceil(np.abs(_premultiplied(a) - _premultiplied(b)).max() - 1e-9)) if a.size else 0


def _trim(layer: np.ndarray) -> Patch | None:
    ys, xs = np.nonzero(layer[:, :, 3])
    if len(xs) == 0:
        return None
    x0, x1, y0, y1 = int(xs.min()), int(xs.max()) + 1, int(ys.min()), int(ys.max()) + 1
    return Patch(layer[y0:y1, x0:x1].copy(), x0, y0)


def _canvas(patch: Patch, shape: tuple[int, int]) -> np.ndarray:
    return composite(np.zeros(shape + (4,), np.uint8), [patch])


@dataclass
class Grouped:
    """One canvas cut into groups."""
    layers: dict[str, Patch]                # group name -> its image and place; "body" is the whole canvas
    pivot: tuple[float, float]              # the neck, canvas px
    jaw: dict                               # {"cx", "cy", "rx", "ry", "drop"}, canvas px
    rest_error: int = 0                     # groups drawn in place vs the image, worst channel difference

    def compose(self, patches: list[Patch] = (), upto: str | None = None) -> np.ndarray:
        """The groups drawn in place, bottom to top, with `patches` drawn right
        over the head; `upto` stops after that group (and its patches)."""
        body = self.layers["body"].rgba
        out = np.zeros_like(body)
        for name in GROUP_ORDER:
            if name in self.layers:
                out = composite(out, [self.layers[name]])
            if name == "head":
                out = composite(out, list(patches))
            if name == upto:
                break
        return out


def below_the_cut(head: np.ndarray) -> np.ndarray:
    """How far each pixel lies below the head cut, px (0 at and above it): per
    column, below the lowest pixel of the head mask (>= 0.5); columns the head
    does not reach take the cut of the nearest columns that it does."""
    h, w = head.shape
    core = head >= 0.5
    cols = np.nonzero(core.any(axis=0))[0]
    if len(cols) == 0:
        return np.zeros((h, w))
    lowest = h - np.argmax(core[::-1, cols], axis=0)          # one past the lowest head row
    cut = np.interp(np.arange(w), cols, lowest.astype(np.float64))
    return np.clip(np.arange(h)[:, None] + 0.5 - cut[None, :], 0, None)


def _smooth_below(d: np.ndarray, edge: float, feather: float) -> np.ndarray:
    """1 well above `edge` (px below the cut), 0 well below it, a smooth step `feather` px wide."""
    t = np.clip((edge - d) / max(feather, 1e-9) + 0.5, 0, 1)
    return t * t * (3 - 2 * t)


def cut_hair_bands(rest: np.ndarray, hair: np.ndarray, head: np.ndarray, face: Box,
                   n: int) -> tuple[dict[str, np.ndarray], np.ndarray]:
    """Cut the long hair that hangs below the head cut out of `rest` into n bands,
    each HAIR_BAND_STEP face heights tall and feathered into the next over half
    of that, so that the hair bends gradually when the head moves (each band takes
    less of the head's movement, hair_band_follow). Hair further down stays with
    the body, feathered into the last band. Under a band the body keeps the
    picture where it is solid (not a fill): a band then moves over a copy of
    itself, a few px of soft doubling instead of a hole or a fill's edge (a fill
    does not redraw what lies under the hair, such as a shoulder's outline).
    Returns ({name: layer}, rest) with the bands, drawn lowest first, over
    rest == the given rest."""
    step = HAIR_BAND_STEP * face.h
    d = below_the_cut(head)
    below = np.clip(hair * (1 - np.clip(head, 0, 1)), 0, 1)
    layer, cut = cut_layer(rest, below * _smooth_below(d, n * step, step / 2), 0, fill=False)
    solid = rest[:, :, 3] == 255
    cut[solid] = rest[solid]
    rest = cut
    bands = {}
    for i in range(1, n + 1):
        m = _smooth_below(d, i * step, step / 2) if i < n else np.ones_like(d)
        bands[f"hair_band_{i}"], layer = cut_layer(layer, m, 0, fill=False)
    return bands, rest


def cut_groups(image: np.ndarray, face: Box, masks: GroupMasks, margin: int = 0,
               hair_bands: int = HAIR_BANDS) -> Grouped:
    """Cut one RGBA picture into groups (body, head, and front or back hair when
    their masks are given; `hair_bands` bands of long hair with a hair mask).
    `image` is the canvas with `margin` px more of the portrait on every side
    (0: the canvas alone); `face`, `masks` and `masks.pivot` are in the image's
    px. The result is in canvas px: the body is the canvas, the other layers may
    reach into the margin."""
    head = masks.head if masks.head is not None else auto_head_mask(image, face)
    layers: dict[str, Patch] = {}
    rest = image
    if masks.front_hair is not None:
        layer, rest = cut_layer(rest, masks.front_hair, max(1, round(0.006 * face.w)))
        if (p := _trim(layer)) is not None:
            layers["front_hair"] = p
    if masks.back_hair is not None:
        head = np.where(masks.back_hair >= 0.5, 0.0, head)
    layer, rest = cut_layer(rest, head, max(1, round(HEAD_BAND * face.w)))
    head_hole = layer[:, :, 3] >= SOLID_ALPHA
    if (p := _trim(layer)) is None:
        raise ValueError("the head mask selects nothing of the picture")
    layers["head"] = p
    if masks.back_hair is not None:
        back = masks.back_hair >= 0.5
        # The back hair runs on under the head (into what was filled in there), so no gap opens between them.
        back = back | (dilate(back, max(1, round(BACK_HAIR_REACH * face.w))) & head_hole)
        layer, rest = cut_layer(rest, back.astype(np.float64), max(1, round(BACK_HAIR_BAND * face.w)))
        if (p := _trim(layer)) is not None:
            layers["back_hair"] = p
    if masks.hair is not None and hair_bands > 0:
        bands, rest = cut_hair_bands(rest, masks.hair, head, face, min(hair_bands, HAIR_BANDS_MAX))
        for name, layer in bands.items():
            if (p := _trim(layer)) is not None:
                layers[name] = p
    if masks.skirt is not None:
        # The skirt sways over her legs: what it covers is filled in from around it, as under the head.
        layer, rest = cut_layer(rest, masks.skirt, max(1, round(0.01 * face.w)))
        if (p := _trim(layer)) is not None:
            layers["skirt"] = p
    side_h, side_w = image.shape[0] - 2 * margin, image.shape[1] - 2 * margin
    layers = {name: Patch(p.rgba, p.x - margin, p.y - margin) for name, p in layers.items()}
    layers["body"] = Patch(rest[margin:margin + side_h, margin:margin + side_w].copy(), 0, 0)
    face = Box(face.x - margin, face.y - margin, face.w, face.h)
    pivot = (masks.pivot[0] - margin, masks.pivot[1] - margin) if masks.pivot else neck_pivot(face)
    mouth = regions_from_face(face).mouth
    top = mouth.cy + 1.6 * mouth.ry              # under the mouth: the jaw mask is 0 here and 1 at the chin
    chin = face.y2 - 0.04 * face.h
    jaw = {"cx": round(face.cx, 2), "cy": round(chin, 2), "rx": round(0.30 * face.w, 2),
           "ry": round(max(1.0, chin - top), 2), "drop": round(JAW_DROP * face.h, 2)}
    g = Grouped(layers, (round(float(pivot[0]), 2), round(float(pivot[1]), 2)), jaw)
    g.rest_error = visible_difference(g.compose(), image[margin:margin + side_h, margin:margin + side_w])
    return g


def recut_patch(patch: Patch, base: np.ndarray, g: Grouped) -> tuple[Patch | None, int, int]:
    """A patch made for the flat base, re-cut for the groups: drawn over the head
    (and under the front hair) it gives the same frame as the old patch over the
    base. It moves with the head, so nothing of it may lie off the head's solid
    part: such pixels are dropped and counted (second value, of the third: the
    pixels the re-cut patch had)."""
    shape = base.shape[:2]
    frame = composite(base, [patch])
    under = g.compose(upto="head")
    hint = _canvas(patch, shape)[:, :, 3].astype(np.float64) / 255
    target = frame
    front = g.layers.get("front_hair")
    if front is not None:
        f = _canvas(front, shape)
        fa = f[:, :, 3:4].astype(np.float64) / 255
        # What must lie under the front hair for the frame to come out: frame = front over target.
        t_pm = (_premultiplied(frame)[:, :, :3] - f[:, :, :3] * fa) / np.maximum(1 - fa, 1e-9)
        target = np.dstack([np.clip(np.rint(t_pm), 0, 255), frame[:, :, 3:4]]).astype(np.uint8)
        target = np.where(fa < 1, target, under)
        hint = np.where(fa[:, :, 0] < 1, hint, 0.0)
    b = patch.box.pad(2).clamp(shape[1], shape[0])
    sub = solve_over(target[b.y:b.y2, b.x:b.x2], under[b.y:b.y2, b.x:b.x2], hint[b.y:b.y2, b.x:b.x2])
    solid = _canvas(g.layers["head"], shape)[b.y:b.y2, b.x:b.x2, 3] >= SOLID_ALPHA
    drawn = sub[:, :, 3] > 0
    dropped = int((drawn & ~solid).sum())
    sub[~solid] = 0
    out = _trim(sub)
    return (Patch(out.rgba, b.x + out.x, b.y + out.y) if out is not None else None), dropped, int(drawn.sum())


def group_margin(side) -> int:
    """Head and hair layers may reach this far beyond the canvas, px: GROUP_MARGIN of its width."""
    return math.ceil(GROUP_MARGIN * _wh(side)[0])


def _outer(crop_box: Box, side, margin: int) -> tuple[Box, tuple[float, float, float, float]]:
    """The canvas plus `margin` target px all round, in full-size px: the integer
    box that holds it, and the exact rectangle inside that box."""
    M = margin * crop_box.w / _wh(side)[0]
    outer = Box.around(crop_box.x - M, crop_box.y - M, crop_box.x2 + M, crop_box.y2 + M)
    return outer, (crop_box.x - M - outer.x, crop_box.y - M - outer.y,
                   crop_box.x2 + M - outer.x, crop_box.y2 + M - outer.y)


def extended_canvas(full: np.ndarray, crop_box: Box, side, base_t: np.ndarray, margin: int) -> np.ndarray:
    """A target's canvas with `margin` px more of the full-size picture on every
    side (transparent where the picture ends). Its middle is `base_t` itself."""
    w, h = _wh(side)
    outer, rect = _outer(crop_box, side, margin)
    ext = resize(crop(full, outer), (w + 2 * margin, h + 2 * margin), rect)
    ext[margin:margin + h, margin:margin + w] = base_t
    return ext


def _mask_on_target(mask: np.ndarray | None, crop_box: Box, side, margin: int = 0) -> np.ndarray | None:
    """A full-size float mask brought to a target's canvas (plus `margin`)."""
    if mask is None:
        return None
    h, w = mask.shape
    outer, rect = _outer(crop_box, side, margin)
    out = np.zeros((outer.h, outer.w), np.float32)
    c = outer.clamp(w, h)
    if c.w and c.h:
        out[c.y - outer.y:c.y2 - outer.y, c.x - outer.x:c.x2 - outer.x] = mask[c.y:c.y2, c.x:c.x2]
    w, h = _wh(side)
    size = (w + 2 * margin, h + 2 * margin)
    return np.clip(np.array(Image.fromarray(out, "F").resize(size, Image.LANCZOS, box=rect)), 0, 1).astype(np.float64)


def _masks_on_target(masks: GroupMasks, crop_box: Box, side, margin: int = 0) -> GroupMasks:
    s = _wh(side)[0] / crop_box.w
    return GroupMasks(*(_mask_on_target(x, crop_box, side, margin)
                        for x in (masks.head, masks.front_hair, masks.back_hair)),
                      pivot=None if masks.pivot is None else
                      ((masks.pivot[0] - crop_box.x) * s + margin, (masks.pivot[1] - crop_box.y) * s + margin),
                      hair=_mask_on_target(masks.hair, crop_box, side, margin),
                      skirt=_mask_on_target(masks.skirt, crop_box, side, margin))


def write_groups(tdir: Path, m: dict, masks: GroupMasks, quantize: bool = False,
                 extended: np.ndarray | None = None, hair_bands: int = HAIR_BANDS,
                 max_turn: float = MAX_TURN_DEG) -> dict:
    """Add the groups to one exported target folder: cut its base, re-cut its
    patches, write the files and the manifest's `groups` and `head`. `extended`
    is the canvas with a margin of the portrait around it (extended_canvas), so
    the head layers hold what the canvas cropped; without it they end at the
    canvas. `masks` are at the size of `extended` (else of the canvas). Returns
    the numbers measured (rest error, dropped patch pixels, bytes). Alpha at or
    above SOLID_ALPHA counts as solid (solidify): the rest error is against the
    base so made solid, and how far alpha rose is reported (solidified_levels)."""
    base, levels = solidify(load_rgba(tdir / m["base"]))
    face = Box.from_dict(m["regions"]["face"]) if (m.get("regions") or {}).get("face") else face_in_portrait(base.shape[1])
    margin = 0 if extended is None else (extended.shape[1] - base.shape[1]) // 2
    if extended is not None:
        extended, more = solidify(extended)
        extended[margin:margin + base.shape[0], margin:margin + base.shape[1]] = base
        levels = max(levels, more)
    g = cut_groups(base if extended is None else extended, Box(face.x + margin, face.y + margin, face.w, face.h),
                   masks, margin, hair_bands)
    before = sum((tdir / f).stat().st_size for f in manifest_files({**m, "groups": []}) if (tdir / f).is_file())
    dropped, share, lost_states = {}, {}, []
    for layer, entry in m["layers"].items():
        for state, e in entry["states"].items():
            if not e.get("file"):
                continue
            p, lost, kept = recut_patch(Patch(load_rgba(tdir / e["file"]), e["x"], e["y"]), base, g)
            if lost:
                dropped[f"{layer}.{state}"] = lost
                share[f"{layer}.{state}"] = round(lost / max(kept, 1), 4)
            if p is None:
                lost_states.append(f"{layer}.{state}")
                (tdir / e["file"]).unlink()
                entry["states"][state] = {"file": None}
            else:
                save_png(p.rgba, tdir / e["file"], quantize)
                entry["states"][state] = {"file": e["file"], **p.box.to_dict()}
    for name in GROUP_ORDER:                      # a group this run did not make must not stay from an earlier one
        if name not in g.layers and (tdir / f"{name}.png").is_file():
            (tdir / f"{name}.png").unlink()
    m["groups"] = []
    for name in GROUP_ORDER:
        if name in g.layers:
            p = g.layers[name]
            save_png(p.rgba, tdir / f"{name}.png", quantize)
            follow = (hair_band_follow(int(name.rsplit("_", 1)[1]), max(HAIR_BAND_NAMES.index(n) + 1 for n in HAIR_BAND_NAMES if n in g.layers))
                      if name in HAIR_BAND_NAMES else GROUP_FOLLOW[name])
            entry = {"name": name, "file": f"{name}.png", **p.box.to_dict(), "follow": follow}
            if name == "skirt":
                entry["sway_deg"] = SKIRT_SWAY_DEG
                entry["sway_pivot"] = {"x": round(p.x + p.rgba.shape[1] / 2, 2), "y": float(p.y)}
            m["groups"].append(entry)
    m["head"] = {"pivot": {"x": g.pivot[0], "y": g.pivot[1]}, "jaw": g.jaw, "max_turn_deg": max_turn}
    m["bytes_total"] = sum((tdir / f).stat().st_size for f in manifest_files(m))
    (tdir / "manifest.json").write_text(json.dumps(m, indent=2) + "\n", encoding="utf-8")
    seam = seam_turn_limit(tdir)
    turn_failed = []
    if seam is not None or max_turn > MAX_TURN_DEG:
        if seam is not None:
            m["head"]["seam_turn_deg"] = seam
        if max_turn > MAX_TURN_DEG and (seam is None or max_turn > seam):
            m["head"]["max_turn_deg"] = MAX_TURN_DEG
            turn_failed.append(f"head.max_turn_deg {max_turn:g} needs hair bands whose seam check allows it ("
                               + ("no bands" if seam is None else f"it allows {seam:g}")
                               + f"): {MAX_TURN_DEG:g} written")
        (tdir / "manifest.json").write_text(json.dumps(m, indent=2) + "\n", encoding="utf-8")
    head = g.layers["head"]
    edge = _canvas(head, base.shape[:2])[:, :, 3] > 0
    cropped = 0 if margin else int(edge[0].sum() + edge[-1].sum() + edge[:, 0].sum() + edge[:, -1].sum())
    failed = [f"{s} was dropped whole (nothing of it lies on the solid head)" for s in lost_states
              if tuple(s.split(".")) in REQUIRED_STATES] + [
        f"{s} lost {v:.1%} of its pixels off the solid head" for s, v in share.items()
        if v > DROP_LIMIT and s not in lost_states] + turn_failed
    return {"rest_error": g.rest_error, "dropped_patch_pixels": dropped, "dropped_share": share,
            "lost_states": lost_states, "failed": failed, "solidified_levels": levels, "margin": margin,
            "head_pixels_cut_at_the_canvas_edge": cropped, "bytes_total": m["bytes_total"],
            "bytes_groups": sum((tdir / e["file"]).stat().st_size for e in m["groups"]),
            "bytes_before": before, "budget_bytes": m.get("budget_bytes"), "groups": [e["name"] for e in m["groups"]],
            "max_turn_deg": m["head"]["max_turn_deg"], "seam_turn_deg": seam}


def seam_turn_limit(folder: Path) -> float | None:
    """The seam check for a pack with hair bands: the most her head may turn, degrees, so that no band slides over the
    picture under it further than the head's own cut slides over the hair at MAX_TURN_DEG (the turn found clean on
    her real art with a feathered head mask). A turned group is a rigid rotation about head.pivot (render_groups, the
    players), so a band with `follow` f slides r * f * angle at distance r from the pivot: computed from the pack's
    own layers, over the pixels where the body under them is solid. None without bands. The head's cut itself slides
    further at a larger turn (over the neck, where no band covers it); this check does not judge that."""
    m = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))
    shape = (m["canvas"]["height"], m["canvas"]["width"])
    alpha = {e["name"]: (_canvas(Patch(load_rgba(folder / e["file"]), e["x"], e["y"]), shape)[:, :, 3],
                         e.get("follow", GROUP_FOLLOW.get(e["name"], 0.5))) for e in m.get("groups") or []}
    bands = [n for n in HAIR_BAND_NAMES if n in alpha]
    if not bands or "head" not in alpha or "body" not in alpha:
        return None
    yy, xx = np.mgrid[0:shape[0], 0:shape[1]]
    r = np.hypot(xx - m["head"]["pivot"]["x"], yy - m["head"]["pivot"]["y"])
    solid = alpha["body"][0] == 255
    near = np.zeros(shape, bool)
    for n in bands:
        near |= alpha[n][0] > 0
    for _ in range(4):                             # the head's cut just above the bands
        g = near.copy()
        g[1:] |= near[:-1]
        g[:-1] |= near[1:]
        g[:, 1:] |= near[:, :-1]
        g[:, :-1] |= near[:, 1:]
        near = g
    head = alpha["head"][0]
    cut = (head > 0) & (head < 255) & solid
    ref = cut & near if (cut & near).any() else cut
    slide = max(float((r * alpha[n][1])[(alpha[n][0] > 0) & solid].max(initial=0.0)) for n in bands)
    if not ref.any() or slide <= 0:
        return MAX_TURN_DEG
    turn = MAX_TURN_DEG * float(r[ref].max()) / slide
    return float(round(min(MAX_TURN_LIMIT, np.floor(turn / SEAM_TURN_STEP + 1e-9) * SEAM_TURN_STEP), 1))


def manifest_files(m: dict) -> list[str]:
    """Every image file a manifest names, once each."""
    names = [m.get("base")]
    names += [e.get("file") for l in (m.get("layers") or {}).values() for e in (l.get("states") or {}).values()]
    names += [e.get("file") for s in (m.get("sequences") or {}).values() for e in s.get("frames") or []]
    names += [e.get("file") for e in m.get("groups") or []]
    return list(dict.fromkeys(n for n in names if n))


PORTRAIT_MATCH_LEVELS = 6      # a portrait resized to a target may differ from that target's base by this much


def group_set(set_dir: Path, masks: GroupMasks | None = None, face: Box | None = None,
              quantize_watch: bool = False, portrait: np.ndarray | None = None,
              hair_bands: int = HAIR_BANDS, max_turn: float = MAX_TURN_DEG) -> dict[str, dict]:
    """Add groups to every target folder under an exported set (`<set>/<target>/manifest.json`).
    `masks`, `face` and `portrait` are in the px of the image the set was made from.
    Without masks the head is cut from the face box alone (auto_head_mask). With
    `portrait` (and `face`) the head layers also hold what lies beyond the canvas
    (GROUP_MARGIN); a portrait that is not the set's own is refused (ValueError)."""
    out = {}
    masks = masks or GroupMasks()
    for f in sorted(set_dir.glob("*/manifest.json")):
        m = json.loads(f.read_text(encoding="utf-8"))
        side = m["canvas"]["width"]
        size = (side, m["canvas"]["height"])
        target = m.get("target") or f.parent.name
        quantize = quantize_watch and str(target).startswith("watch")
        local, extended = GroupMasks(), None
        if face is not None:
            # A full-body target says where its canvas lies in the source (source_box); the others are head and
            # shoulders from the face box.
            crop_box = Box.from_dict(m["source_box"]) if m.get("source_box") else portrait_box(face)
            margin = 0
            if portrait is not None:
                base_t = load_rgba(f.parent / m["base"])
                off = visible_difference(resize(crop(portrait, crop_box), size), base_t)
                if off > PORTRAIT_MATCH_LEVELS and not quantize:
                    raise ValueError(f"{target}: the portrait and --face do not give this set's base "
                                     f"(they differ by {off} levels)")
                margin = group_margin(side)
                extended = extended_canvas(portrait, crop_box, size, base_t, margin)
            local = _masks_on_target(masks, crop_box, size, margin)
        out[target] = write_groups(f.parent, m, local, quantize, extended, hair_bands, max_turn)
    return out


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
    if m.get("target") in ALL_TARGETS and ALL_TARGETS[m["target"]] != cw:
        p.append(f"target {m['target']} wants a {ALL_TARGETS[m['target']]} px canvas, got {cw}")
    if m.get("target") in TARGETS and ch != cw:
        p.append(f"target {m['target']} is square, got {cw}x{ch}")
    fb_section = m.get("full_body")
    if fb_section is not None:
        keys = ("head_top_y", "waist_y", "feet_y")
        if not (isinstance(fb_section, dict) and all(isinstance(fb_section.get(k), (int, float)) for k in keys)):
            p.append("full_body needs head_top_y, waist_y and feet_y (canvas px)")
        elif not 0 < fb_section["head_top_y"] < fb_section["waist_y"] < fb_section["feet_y"] <= ch:
            p.append("full_body: 0 < head_top_y < waist_y < feet_y <= canvas height (room above her hair)")
    elif m.get("target") in FULL_TARGETS:
        p.append(f"target {m['target']} needs full_body")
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

    def check_patch(where: str, e: dict, margin: int = 0) -> None:
        if e.get("file") is None:
            return
        try:
            b = Box.from_dict(e)
        except (KeyError, TypeError, ValueError):
            p.append(f"{where}: needs x, y, width, height")
            return
        if b.x < -margin or b.y < -margin or b.x2 > cw + margin or b.y2 > ch + margin or b.w <= 0 or b.h <= 0:
            p.append(f"{where}: {b} leaves the {cw}x{ch} canvas" + (f" by more than {margin} px" if margin else ""))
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
            if s not in LAYER_STATES[layer] and not drawn_for_a_feeling(layer, s):
                p.append(f"{layer}: unknown state {s!r}")
        d = entry.get("default")
        if d is not None and d not in states:
            p.append(f"{layer}: default {d!r} is not one of its states")
        for s, e in states.items():
            check_patch(f"{layer}.{s}", e)
    for layer, state in REQUIRED_STATES:
        if layer not in layers:
            p.append(f"layer {layer!r} is required")
        elif state not in (layers[layer].get("states") or {}):
            p.append(f"state {layer}.{state} is required (the runtime blinks and lip-syncs with it)")
    for emo, sel in (m.get("emotions") or {}).items():
        for layer, s in sel.items():
            if layer not in layers or s not in layers[layer].get("states", {}):
                p.append(f"emotion {emo}: {layer}={s!r} is not in the manifest")
    for name, sel in (m.get("feelings") or {}).items():
        if name not in FEELINGS and name not in ("smile", "happy"):
            p.append(f"unknown feeling {name!r}")
        if not isinstance(sel, dict) or not sel:
            p.append(f"feeling {name}: needs a state for at least one layer")
            continue
        for layer, s in sel.items():
            if layer not in layers or s not in layers[layer].get("states", {}):
                p.append(f"feeling {name}: {layer}={s!r} is not in the manifest")
    for name, seq in (m.get("sequences") or {}).items():
        if not (isinstance(seq.get("fps"), (int, float)) and seq["fps"] > 0):
            p.append(f"sequence {name}: fps must be positive")
        for i, e in enumerate(seq.get("frames") or []):
            check_patch(f"sequence {name}[{i}]", e)
            head = e.get("head")
            if head is not None and not (isinstance(head, dict) and all(
                    isinstance(head.get(k), (int, float)) and -1 <= head[k] <= 1 for k in HEAD_AXES)):
                p.append(f"sequence {name}[{i}]: head needs yaw, pitch, roll in [-1, 1]")
    groups = m.get("groups")
    if groups is not None:
        if not isinstance(groups, list) or not all(isinstance(e, dict) for e in groups):
            p.append("groups must be a list of {name, file, x, y, width, height, follow}")
            groups = []
        names = [e.get("name") for e in groups]
        for name in names:
            if name not in GROUP_ORDER:
                p.append(f"unknown group {name!r}")
        known = [n for n in names if n in GROUP_ORDER]
        if known != [n for n in GROUP_ORDER if n in known]:
            p.append(f"groups must be in the order {', '.join(GROUP_ORDER)}, each once")
        for need in ("body", "head"):
            if need not in names:
                p.append(f"group {need!r} is required when groups are given")
        for e in groups:
            if e.get("file") is None:
                p.append(f"group {e.get('name')}: needs a file")
                continue
            check_patch(f"group {e.get('name')}", e, 0 if e.get("name") == "body" else group_margin(max(cw, ch)))
            if e.get("name") == "body" and (e.get("x"), e.get("y"), e.get("width"), e.get("height")) != (0, 0, cw, ch):
                p.append("group body must be the whole canvas")
            follow = e.get("follow", GROUP_FOLLOW.get(e.get("name"), 0.5))
            if not (isinstance(follow, (int, float)) and 0 <= follow <= 2):
                p.append(f"group {e.get('name')}: follow must be in [0, 2]")
            if e.get("name") == "skirt":
                sway, pv = e.get("sway_deg"), e.get("sway_pivot")
                if not (isinstance(sway, (int, float)) and not isinstance(sway, bool) and 0 <= sway <= SKIRT_SWAY_MAX):
                    p.append(f"group skirt: sway_deg must be in [0, {SKIRT_SWAY_MAX:g}]")
                if pv is not None and not (isinstance(pv, dict) and all(isinstance(pv.get(k), (int, float))
                                                                         for k in ("x", "y"))):
                    p.append("group skirt: sway_pivot needs x and y (canvas px)")
        head = m.get("head")
        hp = (head or {}).get("pivot") if isinstance(head, dict) else None
        if not (isinstance(hp, dict) and all(isinstance(hp.get(k), (int, float)) for k in ("x", "y"))
                and 0 <= hp["x"] <= cw and 0 <= hp["y"] <= ch):
            p.append("head.pivot (canvas px, inside the canvas) is required when groups are given")
        jaw = (head or {}).get("jaw") if isinstance(head, dict) else None
        if jaw is not None and not (isinstance(jaw, dict) and all(
                isinstance(jaw.get(k), (int, float)) for k in ("cx", "cy", "rx", "ry", "drop"))
                and jaw["rx"] > 0 and jaw["ry"] > 0 and 0 <= jaw["drop"] <= 0.1 * ch):
            p.append("head.jaw needs cx, cy, rx > 0, ry > 0 and drop (at most a tenth of the canvas)")
        turn = (head or {}).get("max_turn_deg") if isinstance(head, dict) else None
        if turn is not None and not (isinstance(turn, (int, float)) and not isinstance(turn, bool)
                                     and 0 < turn <= MAX_TURN_LIMIT):
            p.append(f"head.max_turn_deg must be in (0, {MAX_TURN_LIMIT:g}] degrees")
        seam = (head or {}).get("seam_turn_deg") if isinstance(head, dict) else None
        if seam is not None and not (isinstance(seam, (int, float)) and not isinstance(seam, bool)
                                     and 0 < seam <= MAX_TURN_LIMIT):
            p.append(f"head.seam_turn_deg must be in (0, {MAX_TURN_LIMIT:g}] degrees")
            seam = None
        if isinstance(turn, (int, float)) and turn > MAX_TURN_DEG and not (
                any(e.get("name") in HAIR_BAND_NAMES for e in groups if isinstance(e, dict))
                and seam is not None and turn <= seam):
            p.append(f"head.max_turn_deg over {MAX_TURN_DEG:g} needs hair bands and head.seam_turn_deg at least as "
                     "large (the tool's seam check)")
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


def render_groups(folder: Path, selection: dict[str, str | None] | None = None,
                  head: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> np.ndarray:
    """What the runtime draws from a grouped folder: the groups bottom to top, the
    selected patches right over the head, clipped to the canvas. `head` is
    (roll in degrees clockwise about head.pivot, x, y in canvas px): each group takes
    its `follow` share of it, the patches the head's."""
    m = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))
    side_w, side_h = m["canvas"]["width"], m["canvas"]["height"]
    pad = group_margin(max(side_w, side_h)) + 8
    px, py = m["head"]["pivot"]["x"] + pad, m["head"]["pivot"]["y"] + pad
    out = Image.new("RGBA", (side_w + 2 * pad, side_h + 2 * pad), (0, 0, 0, 0))

    def draw(layer: Image.Image, follow: float) -> None:
        nonlocal out
        if follow and head != (0.0, 0.0, 0.0):
            layer = layer.convert("RGBa").rotate(-head[0] * follow, resample=Image.BICUBIC, center=(px, py),
                                                 translate=(head[1] * follow, head[2] * follow)).convert("RGBA")
        out = Image.alpha_composite(out, layer)

    def placed(entries: list[dict]) -> Image.Image:
        layer = np.zeros((side_h + 2 * pad, side_w + 2 * pad, 4), np.uint8)
        return Image.fromarray(composite(layer, [Patch(load_rgba(folder / e["file"]), e["x"] + pad, e["y"] + pad)
                                                 for e in entries]), "RGBA")

    selection = selection or {}
    for e in m["groups"]:
        follow = e.get("follow", GROUP_FOLLOW.get(e["name"], 0.5))
        draw(placed([e]), follow)
        if e["name"] == "head":
            patches = []
            for layer in LAYER_ORDER:
                entry = m["layers"].get(layer)
                if not entry:
                    continue
                state = selection.get(layer, entry["default"])
                pe = entry["states"].get(state) if state else None
                if pe is None:
                    pe = entry["states"].get(entry["default"]) if entry["default"] else None
                if pe and pe.get("file"):
                    patches.append(pe)
            if patches:
                draw(placed(patches), follow)
    return np.array(out)[pad:pad + side_h, pad:pad + side_w]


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


def _group_command(args) -> int:
    files = [f for f in (args.head_mask, args.front_hair_mask, args.back_hair_mask, args.hair_mask, args.skirt_mask)
             if f is not None]
    problems = check_paths(files + ([args.portrait] if args.portrait else []), args.sets)
    face = None
    if args.face:
        try:
            face = Box(*(int(v) for v in args.face.split(",")))
        except (TypeError, ValueError):
            problems.append("--face must be x,y,w,h")
    pivot = None
    if args.pivot:
        try:
            pivot = tuple(float(v) for v in args.pivot.split(","))
            assert len(pivot) == 2
        except (AssertionError, ValueError):
            problems.append("--pivot must be x,y")
    if (files or pivot or args.portrait) and face is None:
        problems.append("--face is required with a mask file, --portrait or --pivot (it places them on each target)")
    problems += [f"not found: {f}" for f in files + ([args.portrait] if args.portrait else []) if not f.is_file()]
    problems += [f"no <target>/manifest.json under {d}" for d in args.sets if not list(d.glob("*/manifest.json"))]
    masks = GroupMasks(pivot=pivot)
    if not problems and files:
        loaded = {}
        for key, f in (("head", args.head_mask), ("front_hair", args.front_hair_mask),
                       ("back_hair", args.back_hair_mask), ("hair", args.hair_mask), ("skirt", args.skirt_mask)):
            if f is None:
                continue
            with Image.open(f) as im:
                shape = (im.size[1], im.size[0])
            loaded[key] = load_mask(f, shape)
        if len({m.shape for m in loaded.values()}) > 1:
            problems.append("the mask files differ in size; each must be the portrait's size")
        masks = GroupMasks(loaded.get("head"), loaded.get("front_hair"), loaded.get("back_hair"), pivot,
                           loaded.get("hair"), loaded.get("skirt"))
    portrait = load_rgba(args.portrait) if args.portrait and not problems else None
    if portrait is not None and any(m is not None and m.shape != portrait.shape[:2]
                                    for m in (masks.head, masks.front_hair, masks.back_hair, masks.hair, masks.skirt)):
        problems.append("a mask file is not the portrait's size")
    if not 0 < args.max_turn_deg <= MAX_TURN_LIMIT:
        problems.append(f"--max-turn-deg must be in (0, {MAX_TURN_LIMIT:g}]")
    if not 0 <= args.hair_bands <= HAIR_BANDS_MAX:
        problems.append(f"--hair-bands must be 0 to {HAIR_BANDS_MAX}")
    if args.max_turn_deg > MAX_TURN_DEG and args.hair_bands == 0:
        problems.append(f"--max-turn-deg over {MAX_TURN_DEG:g} needs --hair-bands (and their seam check to allow it)")
    if args.hair_mask is not None and args.hair_bands == 0:
        problems.append(f"--hair-mask needs --hair-bands N (1 to {HAIR_BANDS_MAX}; {HAIR_BANDS_SUGGESTED} is a start)")
    for msg in problems:
        print(f"error: {msg}", file=sys.stderr)
    if problems:
        return 2
    if args.hair_mask is not None:
        print("note: hair bands move over a copy of the hair left in the body; check them turned against what lies "
              "under the hair (skin, an outline) before you keep them", file=sys.stderr)
    bad = 0
    report = {}
    for d in args.sets:
        try:
            report[str(d)] = result = group_set(d, masks, face, args.quantize_watch, portrait,
                                                args.hair_bands, args.max_turn_deg)
        except ValueError as e:
            print(f"error: {d}: {e}", file=sys.stderr)
            return 2
        for target, r in result.items():
            quantized = args.quantize_watch and target.startswith("watch")
            if r["rest_error"] > GROUP_REST_LEVELS and not quantized:
                print(f"FAIL {d}/{target}: the groups differ from the base by {r['rest_error']} levels", file=sys.stderr)
                bad += 1
            for why in r["failed"]:
                print(f"FAIL {d}/{target}: {why}", file=sys.stderr)
                bad += 1
            for state in r["lost_states"]:
                if tuple(state.split(".")) not in REQUIRED_STATES:
                    print(f"note {d}/{target}: {state} was dropped whole (off the solid head)", file=sys.stderr)
            if r["budget_bytes"] is not None and r["bytes_total"] >= r["budget_bytes"]:
                print(f"over budget {d}/{target}: {r['bytes_total']} bytes (was {r['bytes_before']}), "
                      f"budget {r['budget_bytes']}", file=sys.stderr)
            if r["head_pixels_cut_at_the_canvas_edge"]:
                print(f"note {d}/{target}: the head touches the canvas edge and no --portrait was given: "
                      "that edge shows as a straight cut when her head moves", file=sys.stderr)
    print(json.dumps(report, indent=2))
    return 1 if bad else 0


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    v = sub.add_parser("validate", help="check manifest.json files and their images")
    v.add_argument("manifests", nargs="+", type=Path)
    c = sub.add_parser("compare", help="measure exported sets side by side")
    c.add_argument("dirs", nargs="+", type=Path)
    g = sub.add_parser("group", help="cut exported sets into body and head groups (art/MANIFEST.md \"Groups\")")
    g.add_argument("sets", nargs="+", type=Path, help="exported set folders (<set>/<target>/manifest.json)")
    g.add_argument("--face", help="the face box x,y,w,h in the portrait's px; needed with any mask file")
    g.add_argument("--head-mask", type=Path, help="image the portrait's size: white (or opaque) = moves with the head")
    g.add_argument("--front-hair-mask", type=Path, help="optional: hair in front of the face (moves a little more)")
    g.add_argument("--back-hair-mask", type=Path, help="optional: hair behind the head (moves a little less)")
    g.add_argument("--portrait", type=Path, help="the RGBA portrait the set was exported from: the head layers then "
                   "also hold what the canvas cropped (the top of her hair), which shows when her head moves")
    g.add_argument("--hair-mask", type=Path, help="optional: long hair; what of it hangs below the head cut is "
                   "cut into --hair-bands bands that follow the head less the further down they hang")
    g.add_argument("--skirt-mask", type=Path, help="optional, full-body sets: the skirt, cut as a layer that sways "
                   "about its waistband (art/MANIFEST.md \"Full body\")")
    g.add_argument("--hair-bands", type=int, default=HAIR_BANDS, help=f"bands of long hair (0 to {HAIR_BANDS_MAX}, "
                   f"default {HAIR_BANDS}; {HAIR_BANDS_SUGGESTED} gives follow 0.8, 0.6, 0.4, 0.2). Check them on the art")
    g.add_argument("--max-turn-deg", type=float, default=MAX_TURN_DEG, help="head.max_turn_deg: the most her head "
                   f"turns, all movements together (default {MAX_TURN_DEG}; more only with --hair-bands, up to what their "
                   "seam check allows)")
    g.add_argument("--pivot", help="the neck x,y in the portrait's px (default: under the chin, from the face box)")
    g.add_argument("--quantize-watch", action="store_true",
                   help="palette PNGs for Watch targets: smaller, but no longer within 2 levels of the base")
    args = ap.parse_args(argv)
    if args.cmd == "group":
        return _group_command(args)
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
