#!/usr/bin/env python3
"""PASS or FAIL per release-probe case on the main thread's bar (crash-hunt, review-62 SHOULD 1).

The app's 100 ms heartbeat (ReleaseProbe.mainGap) logs `STAGE main-gap max=<s> beats=<n>` every 5 s: the longest gap
the main thread went without a beat in that window. The bar: under `--bar` seconds (1 s) in every window of every
case, with her mind running and without. This reads the stage log (compile.yml's "Release probe stage log" step, lines
with `STAGE ` in them), splits the windows by case (`STAGE launch case=<name>`) and by whether her mind was running
(between `mind-request` and `mind-done`), and prints one line each:

    MAIN-GAP-BAR case=mind mind=running windows=28 max=29.219 over=22 FAIL

and a last line with the whole run's verdict. Prints numbers only, never words anyone typed.

    python3 .github/scripts/main_gap_bar.py < stage.log
"""
from __future__ import annotations

import argparse
import re
import sys

LAUNCH = re.compile(r"STAGE launch case=(\S+)")
GAP = re.compile(r"STAGE main-gap max=([\d.]+)")


def verdicts(lines: list[str], bar: float = 1.0) -> list[str]:
    case, running = None, False
    windows: dict[tuple[str, bool], list[float]] = {}
    order: list[tuple[str, bool]] = []
    for line in lines:
        if m := LAUNCH.search(line):
            case, running = m.group(1), False
            continue
        if "STAGE mind-request" in line:
            running = True
        elif "STAGE mind-done" in line or "STAGE mind-error" in line or "STAGE mind-cut" in line:
            running = False
        elif (m := GAP.search(line)) and case is not None:
            key = (case, running)
            if key not in windows:
                windows[key] = []
                order.append(key)
            windows[key].append(float(m.group(1)))
    out = []
    for key in order:
        gaps = windows[key]
        over = sum(g >= bar for g in gaps)
        out.append(f"MAIN-GAP-BAR case={key[0]} mind={'running' if key[1] else 'idle'} windows={len(gaps)} "
                   f"max={max(gaps):.3f} over={over} {'PASS' if over == 0 else 'FAIL'}")
    if not out:
        return ["MAIN-GAP-BAR no main-gap lines: not measured"]
    failed = sum(line.endswith("FAIL") for line in out)
    out.append(f"MAIN-GAP-BAR run bar={bar:g}s {'PASS' if failed == 0 else f'FAIL ({failed} of {len(out)})'}")
    return out


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--bar", type=float, default=1.0)
    args = ap.parse_args(argv)
    for line in verdicts(sys.stdin.read().splitlines(), args.bar):
        print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
