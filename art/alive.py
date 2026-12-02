"""Shared parts of the "alive" sprite generators (decision D-016): targets, face
geometry, the sprite crop, judges/metrics, the manifest and the private-path guard.

layers.py (A: inpainted eye/mouth patches) and pose.py (B: Talking Head Anime 3)
both build on this. Nothing here loads a model: torch and the detectors are
imported lazily, so the tests run on synthetic images without them.

Privacy (D-009): the input portrait and every output stay on the machine that runs
this, in art/private/ or art/out/ (git-ignored) or outside the repository.
"""
from __future__ import annotations

import hashlib
import json
import time
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np
from PIL import Image

ART_DIR = Path(__file__).resolve().parent
REPO_ROOT = ART_DIR.parent
PRIVATE_DIR = ART_DIR / "private"
OUT_DIR = ART_DIR / "out"

SCHEMA = "amika.sprites/1"

# Sprite side in pixels per target. Watch: the 40 mm sprite is spec 4.5's 240 px; the
# others scale with the screen width (40 mm 324 px wide, 41: 352, 42: 374, 44: 368,
# 45: 396, 46: 416, 49: 410; widths from Apple's published screen sizes as known to
# this session, not re-checked here), rounded to an even number.
WATCH_SCREEN_WIDTH = {"watch40": 324, "watch41": 352, "watch42": 374, "watch44": 368,
                      "watch45": 396, "watch46": 416, "watch49": 410}
TARGETS = {name: 2 * round(240 * w / 324 / 2) for name, w in WATCH_SCREEN_WIDTH.items()}
TARGETS["phone"] = 1024
WATCH_BUDGET_BYTES = 200 * 1024  # spec 4.5, per Watch target


# ---------------------------------------------------------------- paths

def _inside(path: Path, parent: Path) -> bool:
    try:
        path.resolve().relative_to(parent.resolve())
        return True
    except ValueError:
        return False


def check_private_path(path: Path, what: str) -> str | None:
    """None when `path` is git-ignored by construction (art/out/, art/private/) or
    outside the repository; else the problem."""
    p = Path(path).expanduser().resolve()
    if _inside(p, REPO_ROOT) and not (_inside(p, OUT_DIR) or _inside(p, PRIVATE_DIR)):
        return (f"{what} is inside the repository; use art/out/ or art/private/ "
                f"(git-ignored) or a folder outside the repository")
    return None


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def verify_sha256(path: Path, expected: str) -> None:
    got = sha256_file(path)
    if got != expected:
        raise ValueError(f"sha256 mismatch for {path}: got {got}, pinned {expected}")


# ---------------------------------------------------------------- face geometry

# hysts/anime-face-detector's 28 landmarks: 0-4 contour, 5-7 / 8-10 brows,
# 11-16 / 17-22 eyes (upper lid 3 points, lower lid 3 points), 23 nose, 24-27 mouth.
EYE_L, EYE_R = list(range(11, 17)), list(range(17, 23))
BROW_L, BROW_R = [5, 6, 7], [8, 9, 10]
MOUTH = [24, 25, 26, 27]


@dataclass
class Box:
    x0: int
    y0: int
    x1: int
    y1: int

    @property
    def w(self) -> int:
        return self.x1 - self.x0

    @property
    def h(self) -> int:
        return self.y1 - self.y0

    def clip(self, w: int, h: int) -> "Box":
        return Box(max(0, self.x0), max(0, self.y0), min(w, self.x1), min(h, self.y1))

    def scaled(self, s: float, dx: float = 0, dy: float = 0) -> "Box":
        return Box(round(self.x0 * s + dx), round(self.y0 * s + dy),
                   round(self.x1 * s + dx), round(self.y1 * s + dy))

    def as_list(self) -> list[int]:
        return [self.x0, self.y0, self.x1, self.y1]


def _box_around(pts: np.ndarray, pad_x: float, pad_y: float) -> Box:
    x0, y0 = pts.min(0)
    x1, y1 = pts.max(0)
    return Box(int(np.floor(x0 - pad_x)), int(np.floor(y0 - pad_y)),
               int(np.ceil(x1 + pad_x)), int(np.ceil(y1 + pad_y)))


@dataclass
class Face:
    """A detected face: bounding box and the 28 landmarks (x, y) in image pixels."""
    bbox: Box
    points: np.ndarray = field(repr=False)

    @property
    def eye_distance(self) -> float:
        c_l = self.points[EYE_L].mean(0)
        c_r = self.points[EYE_R].mean(0)
        return float(np.linalg.norm(c_r - c_l))

    def eye_boxes(self) -> tuple[Box, Box]:
        d = self.eye_distance
        out = []
        for idx in (EYE_L, EYE_R):
            pts = self.points[idx]
            ew = pts[:, 0].max() - pts[:, 0].min()
            # anime eyes are tall: cover from just under the brow to under the lower lid
            out.append(_box_around(pts, pad_x=0.22 * ew, pad_y=0.16 * d))
        return out[0], out[1]

    def eyes_box(self) -> Box:
        a, b = self.eye_boxes()
        return Box(min(a.x0, b.x0), min(a.y0, b.y0), max(a.x1, b.x1), max(a.y1, b.y1))

    def brows_box(self) -> Box:
        d = self.eye_distance
        return _box_around(self.points[BROW_L + BROW_R], 0.08 * d, 0.07 * d)

    def mouth_box(self) -> Box:
        d = self.eye_distance
        c = self.points[MOUTH].mean(0)
        w, h = 0.80 * d, 0.55 * d  # room for an open "a" and a wide smile
        return Box(int(c[0] - w / 2), int(c[1] - h * 0.4), int(c[0] + w / 2), int(c[1] + h * 0.6))

    def cheeks_box(self) -> Box:
        a, b = self.eye_boxes()
        m = self.mouth_box()
        return Box(a.x0, max(a.y1, b.y1), b.x1, m.y0 + m.h // 3)

    def to_json(self) -> dict:
        return {"bbox": self.bbox.as_list(), "points": np.round(self.points, 2).tolist()}

    @classmethod
    def from_json(cls, d: dict) -> "Face":
        return cls(Box(*d["bbox"]), np.asarray(d["points"], dtype=np.float32))


# Pinned detector weights (MIT, hysts/anime-face-detector 0.1.0), read from the HF API 2026-12-02.
DETECTOR_WEIGHTS = {
    "yolov3": ("hysts/anime-face-detector-yolov3", "afdd4226a79ae8bb81f334dbcffd34f8cc000c38",
               "23bbc708146bcbc1c910f00fe152adbc70d7658d875a0121eaf4ee61d978b2c4"),
    "hrnetv2": ("hysts/anime-face-detector-hrnetv2", "9b3435248b26aeb82e2a8578fe9d86d5d57158af",
                "e71271376406a743c01528a0460637fcc06e72aeeea583f85007cc72dc8b7a4a"),
}


def detect_face(image: Image.Image, device: str = "cpu") -> Face:  # needs torch + weights
    """The largest face in `image`, with landmarks, by hysts/anime-face-detector."""
    from anime_face_detector.detector import LandmarkDetector
    from huggingface_hub import hf_hub_download

    paths = {}
    for name, (repo, rev, sha) in DETECTOR_WEIGHTS.items():
        p = Path(hf_hub_download(repo, "model.safetensors", revision=rev))
        verify_sha256(p, sha)
        paths[name] = p
    det = LandmarkDetector(paths["hrnetv2"], "yolov3", paths["yolov3"], device=device)
    rgb = np.asarray(flatten(image, (255, 255, 255)))
    preds = det(np.ascontiguousarray(rgb[:, :, ::-1]))  # BGR
    if not preds:
        raise ValueError("no anime face found in the portrait")
    best = max(preds, key=lambda p: (p["bbox"][2] - p["bbox"][0]) * (p["bbox"][3] - p["bbox"][1]))
    b = best["bbox"]
    return Face(Box(int(b[0]), int(b[1]), int(b[2]), int(b[3])), best["keypoints"][:, :2].astype(np.float32))


# ---------------------------------------------------------------- images

def load_rgba(path: Path) -> Image.Image:
    with Image.open(path) as im:
        return im.convert("RGBA")


def flatten(image: Image.Image, bg=(255, 255, 255)) -> Image.Image:
    base = Image.new("RGBA", image.size, bg + (255,))
    return Image.alpha_composite(base, image.convert("RGBA")).convert("RGB")


def sprite_box(face: Face, size: tuple[int, int]) -> Box:
    """The square crop both generators use for a sprite: head and shoulders,
    the face centred horizontally, its top 0.55 face-heights below the crop top."""
    fh = face.bbox.h
    side = int(round(fh * 2.7))
    cx = (face.bbox.x0 + face.bbox.x1) / 2
    x0 = int(round(cx - side / 2))
    y0 = int(round(face.bbox.y0 - 0.55 * fh))
    return Box(x0, y0, x0 + side, y0 + side)


def crop_padded(image: Image.Image, box: Box) -> Image.Image:
    """Crop that pads with transparency where the box leaves the image."""
    out = Image.new("RGBA", (box.w, box.h), (0, 0, 0, 0))
    out.paste(image.convert("RGBA"), (-box.x0, -box.y0))
    return out


def save_png(image: Image.Image, path: Path, colors: int | None = None) -> int:
    """Save optimised; `colors` quantises to a palette (keeps alpha). Returns bytes."""
    path.parent.mkdir(parents=True, exist_ok=True)
    im = image.convert("RGBA")
    if colors:
        im = im.quantize(colors=colors, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE)
    im.save(path, optimize=True)
    return path.stat().st_size


# ---------------------------------------------------------------- judges / metrics

def _gray(image: Image.Image) -> np.ndarray:
    return np.asarray(flatten(image).convert("L"), dtype=np.float64)


def laplacian_variance(image: Image.Image) -> float:
    """Sharpness: variance of the 4-neighbour Laplacian of the grey image."""
    g = _gray(image)
    lap = (-4 * g[1:-1, 1:-1] + g[:-2, 1:-1] + g[2:, 1:-1] + g[1:-1, :-2] + g[1:-1, 2:])
    return float(lap.var())


def drift(frames: list[Image.Image], exclude: Box | None) -> float:
    """Mean absolute RGBA difference (0-255) between consecutive frames, over the
    pixels outside `exclude` (the face). 0 means the rest of the picture is still."""
    if len(frames) < 2:
        return 0.0
    arrs = [np.asarray(f.convert("RGBA"), dtype=np.float64) for f in frames]
    mask = np.ones(arrs[0].shape[:2], dtype=bool)
    if exclude is not None:
        b = exclude.clip(mask.shape[1], mask.shape[0])
        mask[b.y0:b.y1, b.x0:b.x1] = False
    diffs = [np.abs(a - b)[mask].mean() for a, b in zip(arrs, arrs[1:])]
    return float(np.mean(diffs))


def gradient_energy(arr: np.ndarray, band: np.ndarray) -> float:
    """Mean gradient magnitude of a grey array over the pixels where band is True."""
    gy, gx = np.gradient(arr)
    mag = np.hypot(gx, gy)
    return float(mag[band].mean()) if band.any() else 0.0


def seam_band(alpha: np.ndarray, width: int = 2) -> np.ndarray:
    """Pixels on the border of a patch's mask (alpha > 0), `width` px either side."""
    m = alpha > 0
    grown, shrunk = m.copy(), m.copy()
    for _ in range(width):
        g = grown.copy()
        g[1:] |= grown[:-1]; g[:-1] |= grown[1:]; g[:, 1:] |= grown[:, :-1]; g[:, :-1] |= grown[:, 1:]
        grown = g
        s = shrunk.copy()
        s[1:] &= shrunk[:-1]; s[:-1] &= shrunk[1:]; s[:, 1:] &= shrunk[:, :-1]; s[:, :-1] &= shrunk[:, 1:]
        shrunk = s
    return grown & ~shrunk


def seam_ratio(base: Image.Image, composite: Image.Image, alpha: np.ndarray) -> float:
    """Gradient energy on the mask border of the composite over the same band of the
    base. ~1 means the patch edge adds no visible edge; >>1 means a visible seam."""
    band = seam_band(alpha)
    e_base = gradient_energy(_gray(base), band)
    e_comp = gradient_energy(_gray(composite), band)
    return e_comp / max(e_base, 1e-6)


def eye_openness(image: Image.Image, eye: Box, skin_rgb: tuple[int, int, int]) -> float:
    """Fraction of the eye box that is not skin-coloured: an open anime eye (white,
    iris, pupil, thick lid lines) covers much of its box, a closed one is a thin lash
    line on skin. Compare a state against the open eye of the same face."""
    b = eye.clip(*image.size)
    a = np.asarray(flatten(image).crop((b.x0, b.y0, b.x1, b.y1)), dtype=np.float64)
    dist = np.linalg.norm(a - np.asarray(skin_rgb, dtype=np.float64), axis=2)
    return float((dist > 40).mean())


def skin_colour(image: Image.Image, face: Face) -> tuple[int, int, int]:
    """Median colour of the cheeks (between the eyes' bottoms and the mouth)."""
    b = face.cheeks_box().clip(*image.size)
    a = np.asarray(flatten(image).crop((b.x0, b.y0, b.x1, b.y1))).reshape(-1, 3)
    return tuple(int(v) for v in np.median(a, axis=0))


def composite(base: Image.Image, patch: Image.Image, x: int, y: int) -> Image.Image:
    """Base with an RGBA patch drawn over it at (x, y), exactly as the runtime does."""
    out = base.convert("RGBA").copy()
    layer = Image.new("RGBA", out.size, (0, 0, 0, 0))
    layer.paste(patch, (x, y))
    return Image.alpha_composite(out, layer)


# ---------------------------------------------------------------- manifest

def write_manifest(folder: Path, manifest: dict) -> Path:
    files = {folder / v for v in _files_in(manifest)}
    manifest["bytes_total"] = sum(p.stat().st_size for p in files if p.is_file())
    path = folder / "manifest.json"
    path.write_text(json.dumps(manifest, indent=1))
    return path


def _files_in(m: dict):
    if m.get("base"):
        yield m["base"]
    for layer in m.get("layers", {}).values():
        for st in layer["states"].values():
            if st:
                yield st["file"]
    for fr in m.get("frames", {}).values():
        if "image" in fr:
            yield fr["image"]
        for p in fr.get("patches", []):
            yield p["file"]


def validate_manifest(folder: Path, m: dict) -> list[str]:
    """Problems with a manifest: schema, files present, clips and states resolve."""
    problems = []
    if m.get("schema") != SCHEMA:
        problems.append(f"schema {m.get('schema')!r}, want {SCHEMA}")
    for f in set(_files_in(m)):
        if not (folder / f).is_file():
            problems.append(f"missing file {f}")
    frames = m.get("frames", {})
    for fid, fr in frames.items():
        for lname, st in fr.get("compose", {}).items():
            if st not in m.get("layers", {}).get(lname, {}).get("states", {}):
                problems.append(f"frame {fid}: layer {lname} has no state {st}")
    for cname, clip in m.get("clips", {}).items():
        for fid in clip["frames"]:
            if fid not in frames:
                problems.append(f"clip {cname}: unknown frame {fid}")
    for v, c in m.get("visemes", {}).items():
        if c not in m.get("clips", {}):
            problems.append(f"viseme {v}: unknown clip {c}")
    for s, d in m.get("states", {}).items():
        if d.get("clip") and d["clip"] not in m.get("clips", {}):
            problems.append(f"state {s}: unknown clip {d['clip']}")
    if m.get("target", "").startswith("watch") and m.get("bytes_total", 0) >= WATCH_BUDGET_BYTES:
        problems.append(f"{m['target']}: {m['bytes_total']} bytes, spec 4.5 budget is under {WATCH_BUDGET_BYTES}")
    return problems


class Timer:
    def __enter__(self):
        self.t0, self.c0 = time.perf_counter(), time.process_time()
        return self

    def __exit__(self, *exc):
        self.wall = time.perf_counter() - self.t0
        self.cpu = time.process_time() - self.c0


def render_frame(folder: Path, manifest: dict, frame_id: str) -> Image.Image:
    """Draw one frame as the runtime does: a whole image, or the base with layer
    states (in z order) or patches drawn over it."""
    fr = manifest["frames"][frame_id]
    if "image" in fr:
        return load_rgba(folder / fr["image"])
    out = load_rgba(folder / manifest["base"])
    if "compose" in fr:
        layers = manifest.get("layers", {})
        for lname in sorted(fr["compose"], key=lambda n: layers[n]["z"]):
            st = layers[lname]["states"][fr["compose"][lname]]
            if st:
                out = composite(out, load_rgba(folder / st["file"]), st["x"], st["y"])
    for p in fr.get("patches", []):
        out = composite(out, load_rgba(folder / p["file"]), p["x"], p["y"])
    return out
