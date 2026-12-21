#!/usr/bin/env python3
"""The iPhone app icon's dark and tinted looks (store-ready step 4, HIG 11), made from the current icon: no new art.

iOS shows a dark look on a dark Home Screen and a tinted one when the person tints their icons; with neither given it
derives its own from the light icon, which a white bubble does not survive well. Both are made from
AmikaPhone's AppIcon-1024.png, the only source:

- the foreground: the near-white bubble and sparkle (every channel above 220) with the holes inside them filled (the
  heart), its edge softened by a 0.8 px blur so it keeps its anti-aliasing;
- dark: the foreground as it is, over the icon's own background and shadow darkened to a quarter;
- tinted: the foreground's luminance (Rec. 601) on black, which iOS then tints.

Both are 1024 x 1024 RGB PNGs with no alpha, as the light one is. watchOS has no dark or tinted icon: the Watch keeps
its one icon. Pillow, numpy and scipy are the Bridge's pinned packages (amika-watch-bridge/requirements.txt).

    python3 .github/scripts/app_icon_looks.py            write AppIcon-1024-dark.png and AppIcon-1024-tinted.png
    python3 .github/scripts/app_icon_looks.py --check    exit 1 unless both are there and match the light icon
"""
from __future__ import annotations

import io
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
ICONSET = "AmikaPhone/Assets.xcassets/AppIcon.appiconset"
LIGHT, DARK, TINTED = "AppIcon-1024.png", "AppIcon-1024-dark.png", "AppIcon-1024-tinted.png"
WHITE = 220          # every channel above this: the bubble or the sparkle (the background's palest is 147 at its least)
BACKGROUND = 0.25    # dark: the background and the bubble's shadow at a quarter of their light
EDGE = 0.8           # px of blur on the foreground mask's edge
TOLERANCE = 2        # --check: the most a channel may differ (another Pillow or numpy build may round apart)


def foreground(light: np.ndarray) -> np.ndarray:
    """0..1 per pixel: how much of it is the bubble, heart or sparkle."""
    white = light.min(axis=2) > WHITE
    filled = ndimage.binary_fill_holes(white)
    return np.clip(ndimage.gaussian_filter(filled.astype(float), EDGE), 0.0, 1.0)


def looks(light_png: bytes) -> tuple[np.ndarray, np.ndarray]:
    light = np.asarray(Image.open(io.BytesIO(light_png)).convert("RGB")).astype(float)
    alpha = foreground(light)[..., None]
    dark = light * (alpha + (1 - alpha) * BACKGROUND)
    luminance = light @ np.array([0.299, 0.587, 0.114])
    tinted = np.repeat((luminance * alpha[..., 0])[..., None], 3, axis=2)
    return (np.clip(np.rint(dark), 0, 255).astype(np.uint8), np.clip(np.rint(tinted), 0, 255).astype(np.uint8))


def encode(pixels: np.ndarray) -> bytes:
    out = io.BytesIO()
    Image.fromarray(pixels, "RGB").save(out, "PNG", optimize=True)
    return out.getvalue()


def problems(root: Path) -> list[str]:
    folder = root / ICONSET
    dark, tinted = looks((folder / LIGHT).read_bytes())
    found = []
    for name, want in ((DARK, dark), (TINTED, tinted)):
        path = folder / name
        if not path.is_file():
            found.append(f"{ICONSET}/{name}: missing")
            continue
        image = Image.open(path)
        if image.mode != "RGB" or image.size != (1024, 1024):
            found.append(f"{ICONSET}/{name}: {image.size[0]}x{image.size[1]} {image.mode}, not 1024x1024 RGB")
            continue
        worst = int(np.abs(np.asarray(image).astype(int) - want.astype(int)).max())
        if worst > TOLERANCE:
            found.append(f"{ICONSET}/{name}: not made from {LIGHT} (a channel differs by {worst}): run app_icon_looks.py")
    return found


def main(argv: list[str]) -> int:
    root = Path(argv[argv.index("--root") + 1]) if "--root" in argv else ROOT
    if "--check" in argv:
        found = problems(root)
        for line in found:
            print(f"app icon looks: {line}")
        return 1 if found else 0
    folder = root / ICONSET
    dark, tinted = looks((folder / LIGHT).read_bytes())
    for name, pixels in ((DARK, dark), (TINTED, tinted)):
        (folder / name).write_bytes(encode(pixels))
        print(f"wrote {ICONSET}/{name}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
