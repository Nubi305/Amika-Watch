#!/usr/bin/env python3
"""Check Watch state images against spec 4.5: 240x240, transparent PNG
(RGBA with transparent pixels), all files together under 200 KB.

    python art/check_sizes.py art/out/states/*.png
Exit code 0 when everything passes, 1 otherwise.
"""
from __future__ import annotations

import sys
from pathlib import Path

SIZE = (240, 240)
BUDGET_BYTES = 200_000  # spec 4.5: "< 200KB"


def check(paths: list[Path], size: tuple[int, int] = SIZE,
          budget: int = BUDGET_BYTES) -> list[str]:
    from PIL import Image
    problems = []
    if not paths:
        return ["no files given"]
    total = 0
    for p in paths:
        if not p.is_file():
            problems.append(f"{p}: not found")
            continue
        total += p.stat().st_size
        try:
            with Image.open(p) as im:
                if im.format != "PNG":
                    problems.append(f"{p}: format {im.format}, want PNG")
                if im.size != size:
                    problems.append(f"{p}: size {im.size[0]}x{im.size[1]}, want {size[0]}x{size[1]}")
                if im.mode != "RGBA":
                    problems.append(f"{p}: mode {im.mode}, want RGBA")
                elif im.getchannel("A").getextrema()[0] == 255:
                    problems.append(f"{p}: no transparent pixels (background not removed)")
        except OSError as e:
            problems.append(f"{p}: not an image ({e})")
    if total >= budget:
        problems.append(f"total {total} bytes, budget is under {budget}")
    return problems


def main(argv: list[str] | None = None) -> int:
    paths = [Path(a) for a in (sys.argv[1:] if argv is None else argv)]
    problems = check(paths)
    for msg in problems:
        print(f"FAIL {msg}")
    if not problems:
        print(f"OK {len(paths)} file(s)")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
