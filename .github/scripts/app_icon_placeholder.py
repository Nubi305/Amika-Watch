#!/usr/bin/env python3
"""The placeholder app icon: one flat colour, no text, no likeness (the lead's decision 1, easy-install). It fills the
slot the real art drops into: AmikaPhone/Assets.xcassets/AppIcon.appiconset and the Watch app's, each a single
1024 px source (Xcode 15 and newer make every other size from it). project.yml names the set
(ASSETCATALOG_COMPILER_APPICON_NAME).

    python3 .github/scripts/app_icon_placeholder.py            fill what is missing: the Contents.json files, and the
                                                               placeholder only where no valid icon is there
    python3 .github/scripts/app_icon_placeholder.py --check    exit 1 unless each set has its Contents.json and a valid
                                                               icon: any 1024 x 1024 opaque PNG, not only this one

The real icon: replace AppIcon-1024.png in each set with a 1024 x 1024 PNG with no transparency (App Store Connect
refuses one with an alpha channel). Running this again never overwrites a valid icon. Standard library only.
"""
from __future__ import annotations

import json
import struct
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SIZE = 1024
COLOUR = (0x5F, 0xA8, 0xA0)  # a soft teal, nothing more
FILE = "AppIcon-1024.png"
TARGETS = {"AmikaPhone": "ios", "AmikaWatch": "watchos"}


def png(size: int = SIZE, colour: tuple[int, int, int] = COLOUR) -> bytes:
    """An opaque RGB PNG of one colour (colour type 2: no alpha channel)."""
    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
    row = b"\x00" + bytes(colour) * size
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(row * size, 9)) + chunk(b"IEND", b""))


# store-ready step 4 (HIG 11): the iPhone's set also holds a dark and a tinted look, made from the light icon by
# app_icon_looks.py. watchOS has no such looks: the Watch keeps its one icon.
LOOKS = {"ios": [("dark", "AppIcon-1024-dark.png"), ("tinted", "AppIcon-1024-tinted.png")]}


def contents(platform: str) -> str:
    size = f"{SIZE}x{SIZE}"
    images = [{"filename": FILE, "idiom": "universal", "platform": platform, "size": size}]
    images += [{"appearances": [{"appearance": "luminosity", "value": look}], "filename": name, "idiom": "universal",
                "platform": platform, "size": size} for look, name in LOOKS.get(platform, [])]
    return json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n"


def files() -> dict[str, bytes]:
    out = {}
    for target, platform in TARGETS.items():
        catalog = f"{target}/Assets.xcassets"
        out[f"{catalog}/Contents.json"] = (json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2)
                                           + "\n").encode()
        out[f"{catalog}/AppIcon.appiconset/Contents.json"] = contents(platform).encode()
        out[f"{catalog}/AppIcon.appiconset/{FILE}"] = png()
        for _, name in LOOKS.get(platform, []):
            out[f"{catalog}/AppIcon.appiconset/{name}"] = png()  # a stand-in until app_icon_looks.py makes it
    return out


def icon_problem(path: Path) -> str | None:
    """Why this file is not a usable app icon source, or None: it must be a PNG, 1024 x 1024, with no alpha channel
    (colour type 4 or 6) and no transparency chunk (tRNS). Any such PNG counts, not only the placeholder."""
    try:
        data = path.read_bytes()
    except OSError:
        return "missing"
    if data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        return "not a PNG"
    width, height = struct.unpack(">II", data[16:24])
    if (width, height) != (SIZE, SIZE):
        return f"{width}x{height}, not {SIZE}x{SIZE}"
    if data[25] in (4, 6):
        return "has an alpha channel"
    pos = 8
    while pos + 8 <= len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        if data[pos + 4:pos + 8] == b"tRNS":
            return "has transparency (tRNS)"
        pos += 12 + length
    return None


def problems(root: Path) -> list[str]:
    found = []
    for name, data in files().items():
        path = root / name
        if name.endswith(".png"):
            why = icon_problem(path)
            if why:
                found.append(f"{name}: {why}")
        elif not path.is_file() or path.read_bytes() != data:
            found.append(f"{name}: missing or changed")
    return found


def main(argv: list[str]) -> int:
    root = Path(argv[argv.index("--root") + 1]) if "--root" in argv else ROOT
    if "--check" in argv:
        found = problems(root)
        for line in found:
            print(f"app icon: {line}")
        return 1 if found else 0
    for name, data in files().items():
        path = root / name
        if name.endswith(".png") and icon_problem(path) is None:
            continue  # a valid icon is there (the real art, or the placeholder): never overwritten
        if not path.is_file() or path.read_bytes() != data:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {name}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
