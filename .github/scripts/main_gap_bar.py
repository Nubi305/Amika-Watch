#!/usr/bin/env python3
"""PASS or FAIL per release-probe case on the main thread's bar (crash-hunt, review-62 SHOULD 1; the lead's ruling E).

The app's 100 ms heartbeat (ReleaseProbe.mainGap) logs `STAGE main-gap max=<s> beats=<n> ...` every 5 s: the longest
gap the main thread went without a beat in that window. This reads the stage log (compile.yml's "Release probe stage
log" step, lines with `STAGE ` in them), splits the windows by case (`STAGE launch case=<name>`) and by what her mind did, and prints one line each.

A window belongs to everything that ran in it, not to what ran when its line was logged: a stall holds its own line
back until the stall ends, and by then her reply may be done (Compile 50960220952: 17.2 s while she answered, logged
1 s after `mind-done`, was counted idle and became the reference). So a window is
- `running` if a reply was open at any time in it (`mind-request` to `mind-done`, `mind-error` or `mind-cut`),
- else `learning` if her engine ran for her learner (`engine-in` with no reply open, to its `prompt-read`). It is
  shown, neither judged nor the reference: her engine holds the CPU, so it is not an idle phone,
- else `idle`, the reference (`ref`).

The bar (the lead's ruling E, freeze-root report): under 1 s cannot pass on the 3-vCPU simulator runner, whose main
thread already misses 3.5 s with her mind idle. On CI the bar is: while her mind runs, no window of `--bar` (3) s or
more, and no window longer than the longest with her mind idle in the same run.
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
    case, replying, learning = None, False, False
    replied, learned = False, False  # at any time since the last main-gap line
    windows: dict[tuple[str, str], list[float]] = {}
    order: list[tuple[str, str]] = []
    for line in lines:
        if m := LAUNCH.search(line):
            case = m.group(1)
            replying = learning = replied = learned = False
        elif "STAGE mind-request" in line:
            replying = replied = True
        elif "STAGE mind-done" in line or "STAGE mind-error" in line or "STAGE mind-cut" in line:
            replying = False
        elif "STAGE engine-in" in line and not replying:
            learning = learned = True
        elif "STAGE prompt-read" in line:
            learning = False
        elif (m := GAP.search(line)) and case is not None:
            key = (case, "running" if replied else "learning" if learned else "idle")
            if key not in windows:
                windows[key] = []
                order.append(key)
            windows[key].append(float(m.group(1)))
            replied, learned = replying, learning
    if not order:
        return ["MAIN-GAP-BAR no main-gap lines: not measured"]
    idle = [g for (c, mind), gaps in windows.items() if mind == "idle" for g in gaps]
    idle_max = max(idle) if idle else None
    out, judged, failed = [], 0, 0
    for key in order:
        gaps = windows[key]
        top = max(gaps)
        verdict = {"idle": "ref", "learning": "shown"}.get(key[1])
        if verdict is None:
            judged += 1
            ok = top < bar and (idle_max is None or top <= idle_max)
            failed += not ok
            verdict = "PASS" if ok else "FAIL"
        out.append(f"MAIN-GAP-BAR case={key[0]} mind={key[1]} windows={len(gaps)} max={top:.3f} "
                   f"over1={sum(g >= 1 for g in gaps)} over3={sum(g >= bar for g in gaps)} {verdict}")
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
