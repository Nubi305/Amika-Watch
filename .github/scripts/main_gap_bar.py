#!/usr/bin/env python3
"""PASS or FAIL per release-probe case on the main thread's bar (crash-hunt, review-62 SHOULD 1; the lead's ruling E).

The app's 100 ms heartbeat (ReleaseProbe.mainGap) logs `STAGE main-gap max=<s> beats=<n> ...` every 5 s: the longest
gap the main thread went without a beat in that window. This reads the stage log (compile.yml's "Release probe stage
log" step, lines with `STAGE ` in them), splits the windows by case (`STAGE launch case=<name>`) and by whether her
mind was running (between `mind-request` and `mind-done`, `mind-error` or `mind-cut`), and prints one line each.

The bar (the lead's ruling E, freeze-root report): under 1 s cannot pass on the 3-vCPU simulator runner, whose main
thread already misses 3.5 s with her mind idle. On CI the bar is: while her mind runs, no window of `--bar` (3) s or
more, and no window longer than the longest with her mind idle in the same run. Idle rows are the reference (`ref`).
The under-1 s bar is the iPhone's (PhoneHangWatch, the checkup's freeze probe), never this runner's.

    MAIN-GAP-BAR case=mind mind=running windows=20 max=26.015 over1=20 over3=12 FAIL
    MAIN-GAP-BAR case=no-mind mind=idle windows=22 max=15.830 over1=14 over3=5 ref
    MAIN-GAP-BAR run bar=3s-while-running idle-max=15.830 FAIL (1 of 1)

Prints numbers only, never words anyone typed.

    python3 .github/scripts/main_gap_bar.py < stage.log
"""
from __future__ import annotations

import argparse
import re
import sys

LAUNCH = re.compile(r"STAGE launch case=(\S+)")
GAP = re.compile(r"STAGE main-gap max=([\d.]+)")


def verdicts(lines: list[str], bar: float = 3.0) -> list[str]:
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
    if not order:
        return ["MAIN-GAP-BAR no main-gap lines: not measured"]
    idle = [g for (c, r), gaps in windows.items() if not r for g in gaps]
    idle_max = max(idle) if idle else None
    out, judged, failed = [], 0, 0
    for key in order:
        gaps = windows[key]
        top = max(gaps)
        counts = f"windows={len(gaps)} max={top:.3f} over1={sum(g >= 1 for g in gaps)} over3={sum(g >= bar for g in gaps)}"
        if not key[1]:
            out.append(f"MAIN-GAP-BAR case={key[0]} mind=idle {counts} ref")
            continue
        judged += 1
        ok = top < bar and (idle_max is None or top <= idle_max)
        failed += not ok
        out.append(f"MAIN-GAP-BAR case={key[0]} mind=running {counts} {'PASS' if ok else 'FAIL'}")
    idle_text = f"{idle_max:.3f}" if idle_max is not None else "none"
    if judged == 0:
        out.append(f"MAIN-GAP-BAR run bar={bar:g}s-while-running idle-max={idle_text} not measured (her mind never ran)")
    else:
        out.append(f"MAIN-GAP-BAR run bar={bar:g}s-while-running idle-max={idle_text} "
                   f"{'PASS' if failed == 0 else f'FAIL ({failed} of {judged})'}")
    return out


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--bar", type=float, default=3.0)
    args = ap.parse_args(argv)
    for line in verdicts(sys.stdin.read().splitlines(), args.bar):
        print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
