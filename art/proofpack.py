#!/usr/bin/env python3
"""A made-up art pack for the art-pack proof (.github/workflows/art-proof.yml, docs/ALIVE.md "Proof on a simulator").

D-009: Amika's real art is private and never reaches git or CI. This draws a stand-in that nobody could take for
her or for the drawn fallback face: a green block head with flat, pure-colour eyes and mouths, one colour per state,
so a UI test can tell from a screenshot which art is on screen and which eye and mouth state is drawn
(Amika*UITests/ArtProofCheck.swift holds the same colours; art/test_proofpack.py keeps the two in step).

    python3 art/proofpack.py OUT_DIR        # writes OUT_DIR/layers/<target>/{manifest.json, base.png, <layer>_<state>.png}

All 8 targets of art/MANIFEST.md, schema amika-alive/1. Standard library only (the macOS runner needs no pip
install); nothing here reads an image, a model or anything from a person.
"""
from __future__ import annotations

import json
import struct
import sys
import zlib
from pathlib import Path

SCHEMA = "amika-alive/1"
# art/MANIFEST.md: target -> canvas side in px.
TARGETS = {"phone": 1024, "watch-40": 240, "watch-41": 260, "watch-42": 276, "watch-44": 272, "watch-45": 294,
           "watch-46": 308, "watch-49": 304}
WATCH_BUDGET_BYTES = 200_000

RGB = tuple[int, int, int]
# The head: no colour of the drawn fallback (AmikaCore PetPalette) is near it.
HEAD: RGB = (0, 200, 0)
# One flat colour per state. A UI test names the state on screen by the colour it finds.
EYES: dict[str, RGB] = {
    "open": (0, 0, 255),
    "half": (0, 255, 255),
    "closed": (255, 255, 0),
    "happy_closed": (255, 128, 0),
}
MOUTHS: dict[str, RGB] = {
    "closed": (16, 16, 16),
    "a": (255, 0, 255),
    "i": (255, 0, 0),
    "u": (128, 0, 255),
    "e": (160, 80, 0),
    "o": (255, 0, 128),
    "smile": (0, 128, 128),
}

# Boxes in the unit square (x0, y0, x1, y1). The eye box lies inside AliveBlinkCheck.eyes (x 0.24-0.76, y 0.44-0.76),
# so the drawn face's blink judge works on this art unchanged.
HEAD_BOX = (0.12, 0.10, 0.88, 0.96)
EYE_BOX = (0.28, 0.50, 0.72, 0.62)
MOUTH_BOX = (0.34, 0.76, 0.66, 0.90)
# Each eye and mouth shape, inside its box (unit square of the box).
LEFT_EYE, RIGHT_EYE = (0.05, 0.08, 0.36, 0.92), (0.64, 0.08, 0.95, 0.92)
EYE_SHAPES = {  # the part of each eye that is filled
    "open": (0.0, 0.0, 1.0, 1.0),
    "half": (0.0, 0.5, 1.0, 1.0),
    "closed": (0.0, 0.25, 1.0, 0.75),
    "happy_closed": (0.0, 0.0, 1.0, 0.5),
}
MOUTH_SHAPES = {
    "closed": (0.12, 0.42, 0.88, 0.58),
    "a": (0.10, 0.05, 0.90, 0.95),
    "i": (0.05, 0.30, 0.95, 0.70),
    "u": (0.35, 0.15, 0.65, 0.85),
    "e": (0.05, 0.20, 0.95, 0.80),
    "o": (0.25, 0.05, 0.75, 0.95),
    "smile": (0.05, 0.55, 0.95, 0.95),
}
EMOTIONS = {
    "idle": {"eyes": "open", "mouth": "closed"},
    "talking": {"eyes": "open", "mouth": "a"},
    "happy": {"eyes": "happy_closed", "mouth": "smile"},
}


def png(width: int, height: int, pixels: list[bytearray]) -> bytes:
    """An 8-bit RGBA PNG from rows of RGBA bytes."""
    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    raw = b"".join(b"\x00" + bytes(row) for row in pixels)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


class Canvas:
    def __init__(self, width: int, height: int, fill: RGB | None = None):
        self.width, self.height = width, height
        cell = bytes((*fill, 255)) if fill else bytes(4)
        self.rows = [bytearray(cell * width) for _ in range(height)]

    def rect(self, x0: int, y0: int, x1: int, y1: int, colour: RGB) -> None:
        cell = bytes((*colour, 255))
        x0, x1 = max(0, x0), min(self.width, x1)
        for y in range(max(0, y0), min(self.height, y1)):
            self.rows[y][x0 * 4:x1 * 4] = cell * (x1 - x0)

    def png(self) -> bytes:
        return png(self.width, self.height, self.rows)


def _px(box: tuple[float, float, float, float], side: int) -> tuple[int, int, int, int]:
    return tuple(round(v * side) for v in box)  # type: ignore[return-value]


def _inside(outer: tuple[int, int, int, int], inner: tuple[float, float, float, float]) -> tuple[int, int, int, int]:
    x0, y0, x1, y1 = outer
    w, h = x1 - x0, y1 - y0
    return (x0 + round(inner[0] * w), y0 + round(inner[1] * h), x0 + round(inner[2] * w), y0 + round(inner[3] * h))


def _draw_eyes(canvas: Canvas, box: tuple[int, int, int, int], state: str) -> None:
    for eye in (LEFT_EYE, RIGHT_EYE):
        whole = _inside(box, eye)
        canvas.rect(*_inside(whole, EYE_SHAPES[state]), EYES[state])


def _draw_mouth(canvas: Canvas, box: tuple[int, int, int, int], state: str) -> None:
    canvas.rect(*_inside(box, MOUTH_SHAPES[state]), MOUTHS[state])


def _patch(side: int, unit_box: tuple[float, float, float, float], draw, state: str) -> tuple[bytes, dict]:
    """A layer state as its own image: the head colour with the state's shape, the size of the layer's box."""
    x0, y0, x1, y1 = _px(unit_box, side)
    canvas = Canvas(x1 - x0, y1 - y0, HEAD)
    draw(canvas, (0, 0, x1 - x0, y1 - y0), state)
    return canvas.png(), {"x": x0, "y": y0, "width": x1 - x0, "height": y1 - y0}


def write_target(folder: Path, target: str) -> dict:
    side = TARGETS[target]
    folder.mkdir(parents=True, exist_ok=True)
    base = Canvas(side, side)  # transparent around the head
    base.rect(*_px(HEAD_BOX, side), HEAD)
    _draw_eyes(base, _px(EYE_BOX, side), "open")
    _draw_mouth(base, _px(MOUTH_BOX, side), "closed")
    files = {"base.png": base.png()}
    layers: dict[str, dict] = {
        "eyes": {"default": "open", "states": {"open": {"file": None}}},
        "mouth": {"default": "closed", "states": {"closed": {"file": None}}},
    }
    for state in EYES:
        if state != "open":
            data, box = _patch(side, EYE_BOX, _draw_eyes, state)
            files[f"eyes_{state}.png"] = data
            layers["eyes"]["states"][state] = {"file": f"eyes_{state}.png", **box}
    for state in MOUTHS:
        if state != "closed":
            data, box = _patch(side, MOUTH_BOX, _draw_mouth, state)
            files[f"mouth_{state}.png"] = data
            layers["mouth"]["states"][state] = {"file": f"mouth_{state}.png", **box}
    hx0, hy0, hx1, hy1 = _px(HEAD_BOX, side)
    manifest = {
        "schema": SCHEMA, "target": target, "method": "layers",
        "canvas": {"width": side, "height": side}, "base": "base.png",
        "pivot": {"x": 0.5, "y": 0.92},
        "regions": {"face": {"x": hx0, "y": hy0, "width": hx1 - hx0, "height": hy1 - hy0}},
        "layers": layers, "emotions": EMOTIONS,
        "bytes_total": sum(len(data) for data in files.values()),
        "budget_bytes": WATCH_BUDGET_BYTES if target.startswith("watch") else None,
        "credits": ["Made-up test art (art/proofpack.py). Not Amika."],
    }
    for name, data in files.items():
        (folder / name).write_bytes(data)
    (folder / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def write_pack(out: Path) -> dict[str, dict]:
    """The art tools' layout: OUT/layers/<target>/. Returns the manifests."""
    return {target: write_target(out / "layers" / target, target) for target in TARGETS}


def main(argv: list[str]) -> int:
    if len(argv) != 1:
        print("usage: proofpack.py OUT_DIR", file=sys.stderr)
        return 2
    manifests = write_pack(Path(argv[0]))
    print(f"ok {len(manifests)} targets, {sum(m['bytes_total'] for m in manifests.values())} bytes of images")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
