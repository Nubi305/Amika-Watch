#!/usr/bin/env python3
"""release-gate (docs/briefs/release-gate.md, step 2): prints the release-screens job's screenshots into the log and
says, per surface, which look of hers is on it.

    storm_screens.py print --folder DIR --device iphone|watch --pass none|pack|pack-dark-large
    storm_screens.py summary --log LOG [--want none:iphone,pack:watch]   (those passes' output, joined; all by default)
                                             exit 1 on a drawn character or a surface not captured

DIR holds PNGs named screen-<surface>.png (StormScreensUITests, StormWatchScreensUITests; name_screens.py gives them
their names). For each: one line

    SCREENS-LOOK surface=home device=iphone pass=none seen=pack|drawn|none pack=0.00% hair=1.20% skin=2.10%

and the picture between SCREENSHOT-BEGIN/END, 420 px (decode with screens_from_log.py).

`seen` is read from the pixels, not from what the app says of itself: "pack" is the made-up pack's green
(art/proofpack.py HEAD), "drawn" is patches of the drawn character's own hair with her blue (eyes, ribbons) and her
skin right beside them (AmikaCore Pet.swift). Shares of the whole picture are printed but decide nothing for
"drawn": run 50974316515 read setup's pink icons as her and could have missed a face as small as the Live Activity's. R-27806: the drawn character is on no surface, in any pass. A look in other colours reads "none": the
pictures are there to be looked at (docs/briefs/release-qa.md), and this line does not replace that.
"""
from __future__ import annotations

import argparse
import base64
import re
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

RGB = tuple[int, int, int]
HAIR: RGB = (0xF7, 0xA8, 0xC4)
HAIR_SHADE: RGB = (0xE0, 0x7B, 0xA3)
SKIN: RGB = (0xFF, 0xE9, 0xDF)
NEAR = 26          # per channel: a screenshot is in the display's colours, and JPEG and scaling shift them a little
PACK_MIN = 0.4     # percent of the picture
PATCH = 4          # a patch of hair is PATCH x PATCH pixels, four in five of them hair
BESIDE = 2         # cells of 8 pixels: how near her blue and her skin have to be
DRAWN_PATCHES = 5  # run 50974316515: 13 on the Live Activity's face (the smallest), 0 on every picture without her

# What a release must show, per device. The passes with larger text and dark mode cover the app's own screens.
IPHONE = ("home", "float-layer", "widget", "live-activity", "crisis-card", "setup", "checkup", "settings-art")
IPHONE_APP = ("home", "crisis-card", "checkup", "settings-art")
WATCH = ("watch-home", "watch-talk", "watch-face")
# No simulator can show these: named in every summary so a reviewer knows nobody saw them, never counted as captured.
# iOS offers no Picture in Picture in CI's simulator (claude/v15-float; run 50974316515 saw no window in either pass), so
# her window itself is for a real iPhone; "float-layer" is the picture the system would float, as Home holds it.
NOT_IN_A_SIMULATOR = ("float", "watch-complication")
WANTED = {"none": IPHONE + WATCH, "pack": IPHONE + WATCH, "pack-dark-large": IPHONE_APP}


def read_bmp(data: bytes) -> tuple[int, int, list[bytes]]:
    """Width, height and rows of BGR(A) bytes joined as RGB triples, from an uncompressed 24- or 32-bit BMP."""
    if data[:2] != b"BM":
        raise ValueError("not a BMP")
    start, = struct.unpack_from("<I", data, 10)
    width, height, _, bits = struct.unpack_from("<iiHH", data, 18)
    if bits not in (24, 32):
        raise ValueError(f"{bits}-bit BMP")
    step, stride, height = bits // 8, (width * bits // 8 + 3) // 4 * 4, abs(height)
    rows = []
    for y in range(height):
        row = data[start + y * stride:start + y * stride + width * step]
        rows.append(bytes(b for x in range(0, len(row), step) for b in (row[x + 2], row[x + 1], row[x])))
    return width, height, rows


def near(p: RGB, q: RGB) -> bool:
    return all(abs(a - b) <= NEAR for a, b in zip(p, q))


def blue(p: RGB) -> bool:
    """Her eyes' and ribbons' blue."""
    r, g, b = p
    return b > 170 and b - r > 70 and 0 < b - g < 110 and g > r + 30


def drawn_patches(rows: list[bytes]) -> int:
    """How many patches of her hair have both her blue and her skin beside them."""
    width, height = len(rows[0]) // 3 if rows else 0, len(rows)
    hair = [bytearray(width) for _ in range(height)]
    blues, skins = set(), set()
    for y, row in enumerate(rows):
        for x in range(width):
            p = (row[3 * x], row[3 * x + 1], row[3 * x + 2])
            if near(p, HAIR):
                hair[y][x] = 1
            elif near(p, SKIN) and p[0] - p[2] > 12:
                skins.add((x // 8, y // 8))
            elif blue(p):
                blues.add((x // 8, y // 8))

    def beside(x: int, y: int, cells: set[tuple[int, int]]) -> bool:
        near_by = range(-BESIDE, BESIDE + 1)
        return any((x // 8 + i, y // 8 + j) in cells for i in near_by for j in near_by)

    return sum(1 for y in range(0, height - PATCH + 1, 2) for x in range(0, width - PATCH + 1, 2)
               if sum(sum(hair[y + j][x:x + PATCH]) for j in range(PATCH)) >= 0.8 * PATCH * PATCH
               and beside(x, y, blues) and beside(x, y, skins))


def look(rows: list[bytes]) -> tuple[str, dict[str, float]]:
    """("pack" | "drawn" | "none", the percentages it was decided on)."""
    count = {"pack": 0, "hair": 0, "shade": 0, "skin": 0}
    total = 0
    for row in rows:
        for i in range(0, len(row), 3):
            r, g, b = p = (row[i], row[i + 1], row[i + 2])
            total += 1
            if g > 150 and g - r > 80 and g - b > 80:
                count["pack"] += 1
            elif near(p, HAIR):
                count["hair"] += 1
            elif near(p, HAIR_SHADE):
                count["shade"] += 1
            elif near(p, SKIN) and r - b > 12:  # not a white or grey card
                count["skin"] += 1
    share = {k: 100 * v / max(1, total) for k, v in count.items()}
    if drawn_patches(rows) >= DRAWN_PATCHES:
        return "drawn", share  # before the pack: a drawn character beside the pack is still one
    return ("pack" if share["pack"] >= PACK_MIN else "none"), share


def sips(source: Path, target: Path, *options: str) -> bool:
    return subprocess.run(["sips", *options, str(source), "--out", str(target)], capture_output=True).returncode == 0


def surface(path: Path) -> str:
    return re.sub(r"(_\d+_[0-9A-Fa-f-]{36})?\.png$", "", path.name).removeprefix("screen-")


def print_folder(folder: Path, device: str, which: str) -> int:
    shots = sorted(folder.rglob("screen-*.png")) if folder.is_dir() else []
    with tempfile.TemporaryDirectory() as tmp:
        bmp, jpg = Path(tmp) / "s.bmp", Path(tmp) / "s.jpg"
        for shot in shots:
            name = surface(shot)
            if not sips(shot, bmp, "-Z", "420", "-s", "format", "bmp"):
                print(f"SCREENS-NOT-MEASURED surface={name} device={device} pass={which} reason=unreadable-picture")
                continue
            seen, share = look(read_bmp(bmp.read_bytes())[2])
            print(f"SCREENS-LOOK surface={name} device={device} pass={which} seen={seen} "
                  + " ".join(f"{k}={share[k]:.2f}%" for k in ("pack", "hair", "shade", "skin")))
            if sips(shot, jpg, "-Z", "420", "-s", "format", "jpeg", "-s", "formatOptions", "60"):
                text = base64.b64encode(jpg.read_bytes()).decode()
                print(f"SCREENSHOT-BEGIN {which}/{device}-{name}.png")
                print("\n".join(text[i:i + 1000] for i in range(0, len(text), 1000)))
                print("SCREENSHOT-END", flush=True)
    print(f"SCREENS-PRINTED device={device} pass={which} pictures={len(shots)}")
    return 0


LOOK = re.compile(r"SCREENS-LOOK surface=(\S+) device=\S+ pass=(\S+) seen=(\w+)")
MISSED = re.compile(r"SCREENS-NOT-MEASURED surface=(\S+) device=\S+ pass=(\S+) reason=(\S+)")


def wanted(want: str) -> dict[str, tuple[str, ...]]:
    """The surfaces of "none:iphone,pack:watch"; an unknown pass or device is an error, never an empty list that passes."""
    if not want:
        return WANTED
    out: dict[str, tuple[str, ...]] = {}
    for part in want.split(","):
        which, _, device = part.partition(":")
        surfaces = tuple(s for s in WANTED[which] if (s in WATCH) == {"iphone": False, "watch": True}[device])
        if not surfaces:
            raise KeyError(part)
        out[which] = out.get(which, ()) + surfaces
    return out


def summary(log: str, want: str = "") -> tuple[list[str], bool]:
    """The closing lines, and whether every surface was captured with no drawn character on any."""
    seen = {(w, s): k for s, w, k in LOOK.findall(log)}
    reasons = {(w, s): r for s, w, r in MISSED.findall(log)}
    lines, missing = [], []
    for which, surfaces in wanted(want).items():
        for want in surfaces:
            if not any(w == which and (s == want or s.startswith(want + "-")) for w, s in seen):
                missing.append(f"{which}/{want}")
                lines.append(f"SCREENS-MISSING pass={which} surface={want} "
                             f"reason={reasons.get((which, want), 'no-picture-and-no-reason')}")
    drawn = sorted(f"{w}/{s}" for (w, s), k in seen.items() if k == "drawn")
    lines += [f"SCREENS-DRAWN {d}: the drawn character is on it (R-27806)" for d in drawn]
    ok = not missing and not drawn
    lines.append(f"SCREENS-SUMMARY result={'pass' if ok else 'fail'} captured={len(seen)} missing={len(missing)} "
                 f"drawn={len(drawn)} never-seen-here={','.join(NOT_IN_A_SIMULATOR)}")
    return lines, ok


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="command", required=True)
    p = sub.add_parser("print")
    p.add_argument("--folder", type=Path, required=True)
    p.add_argument("--device", choices=("iphone", "watch"), required=True)
    p.add_argument("--pass", dest="which", choices=tuple(WANTED), required=True)
    s = sub.add_parser("summary")
    s.add_argument("--log", type=Path, required=True)
    s.add_argument("--want", default="")
    a = ap.parse_args(argv)
    if a.command == "print":
        return print_folder(a.folder, a.device, a.which)
    lines, ok = summary(a.log.read_text(errors="replace") if a.log.exists() else "", a.want)
    print("\n".join(lines))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
