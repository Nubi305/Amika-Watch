#!/usr/bin/env python3
"""The placeholder app icon: one flat colour, no text, no likeness (the lead's decision 1, easy-install). It fills the
slot the real art drops into: AmikaPhone/Assets.xcassets/AppIcon.appiconset and the Watch app's, each a single
1024 px source (Xcode 15 and newer make every other size from it). project.yml names the set
(ASSETCATALOG_COMPILER_APPICON_NAME).

    python3 .github/scripts/app_icon_placeholder.py            write the two sets (only where the files differ)
    python3 .github/scripts/app_icon_placeholder.py --check    exit 1 unless the repo's sets are what it writes

The real icon: replace AppIcon-1024.png in each set with a 1024 x 1024 PNG with no transparency (App Store Connect
refuses one with an alpha channel), and stop running this. Standard library only.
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


def contents(platform: str) -> str:
    return json.dumps({"images": [{"filename": FILE, "idiom": "universal", "platform": platform,
                                   "size": f"{SIZE}x{SIZE}"}], "info": {"author": "xcode", "version": 1}},
                      indent=2) + "\n"


def files() -> dict[str, bytes]:
    out = {}
    for target, platform in TARGETS.items():
        catalog = f"{target}/Assets.xcassets"
        out[f"{catalog}/Contents.json"] = (json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2)
                                           + "\n").encode()
        out[f"{catalog}/AppIcon.appiconset/Contents.json"] = contents(platform).encode()
        out[f"{catalog}/AppIcon.appiconset/{FILE}"] = png()
    return out


def main(argv: list[str]) -> int:
    root = Path(argv[argv.index("--root") + 1]) if "--root" in argv else ROOT
    wanted = files()
    if "--check" in argv:
        stale = [name for name, data in wanted.items()
                 if not (root / name).is_file() or (root / name).read_bytes() != data]
        for name in stale:
            print(f"not the placeholder's: {name}")
        return 1 if stale else 0
    for name, data in wanted.items():
        path = root / name
        if not path.is_file() or path.read_bytes() != data:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {name}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
