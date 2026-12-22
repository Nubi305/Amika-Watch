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
- else `after` if her mind had answered in this launch already: judged as `running` is, so a stall that comes once her
  reply is done neither passes as an idle phone nor becomes the reference,
- else `idle`, the reference (`ref`): windows before her first reply of a launch.

The bar (the lead's ruling E, freeze-root report): under 1 s cannot pass on the 3-vCPU simulator runner, whose main
thread already misses 3.5 s with her mind idle. On CI the bar is, for `running` and for `after`: no window of `--bar`
(3) s or more; none longer than the longest idle window of the same run; and the median window under `--often` (1) s,
or no more than the idle median (2.9 s in every window is a frozen Chat too, unless the idle runner does the same).
The under-1 s bar is the iPhone's (PhoneHangWatch, the checkup's freeze probe), never this runner's.

    MAIN-GAP-BAR case=mind mind=running windows=20 max=26.015 median=2.100 over1=20 over3=12 FAIL
    MAIN-GAP-BAR case=no-mind mind=idle windows=22 max=15.830 median=1.200 over1=14 over3=5 ref
    MAIN-GAP-BAR run bar=3s-while-running idle-max=15.830 FAIL (1 of 1)
    MAIN-GAP-BAR blind: ...

The `blind` line says what these lines cannot tell: seconds with no window logged (a stall that never ended, or the app
gone), replies with no end in the log, and the learning windows, which are not judged.

Exit code: 0 PASS, 1 FAIL, 2 not measured (no windows, or her mind never ran).

Prints numbers only, never words anyone typed.

    python3 .github/scripts/main_gap_bar.py < stage.log
"""
from __future__ import annotations

import argparse
import re
import sys
from statistics import median

LAUNCH = re.compile(r"STAGE launch case=(\S+)")
GAP = re.compile(r"STAGE main-gap max=([\d.]+)")
CLOCK = re.compile(r"\b(\d\d):(\d\d):(\d\d(?:\.\d+)?)")
WINDOW = 5.0  # ReleaseProbe logs a window this often; a stall holds the line back by its own length


def clock(line: str) -> float | None:
    m = CLOCK.search(line.split("STAGE ", 1)[0])
    return int(m[1]) * 3600 + int(m[2]) * 60 + float(m[3]) if m else None


def verdicts(lines: list[str], bar: float = 3.0, often: float = 1.0) -> tuple[list[str], int]:
    """The lines to print and the exit code."""
    case, replying, learning, answered = None, False, False, False
    replied, learned = False, False  # at any time since the last main-gap line
    windows: dict[tuple[str, str], list[float]] = {}
    seen = last = None  # when the last window was logged (or the launch), and the last line of this launch
    unseen, untimed, endless = 0.0, False, 0

    def close() -> None:  # the launch is over: what came after its last window, and a reply that never ended
        nonlocal unseen, endless
        if seen is not None and last is not None:
            unseen += max(0.0, (last - seen) % 86400 - WINDOW - 1)
        endless += replying

    for line in lines:
        if "STAGE " not in line:
            continue
        at = clock(line)
        if m := LAUNCH.search(line):
            close()
            case = m.group(1)
            replying = learning = replied = learned = answered = False
            seen = last = at
            continue
        last = at if at is not None else last
        if "STAGE mind-request" in line:
            endless += replying
            replying = replied = answered = True
        elif "STAGE mind-done" in line or "STAGE mind-error" in line or "STAGE mind-cut" in line:
            replying = False
        elif "STAGE engine-in" in line and not replying:
            learning = learned = True
        elif "STAGE prompt-read" in line:
            learning = False
        elif (m := GAP.search(line)) and case is not None:
            gap = float(m.group(1))
            kind = "running" if replied else "learning" if learned else "after" if answered else "idle"
            windows.setdefault((case, kind), []).append(gap)
            if at is None or seen is None:
                untimed = True
            else:
                unseen += max(0.0, (at - seen) % 86400 - WINDOW - gap - 1)
            seen = at
            replied, learned = replying, learning
    close()
    if not windows:
        return ["MAIN-GAP-BAR no main-gap lines: not measured"], 2
    idle = [g for (_, kind), gaps in windows.items() if kind == "idle" for g in gaps]
    out, judged, failed, ran = [], 0, 0, False
    for (name, kind), gaps in windows.items():
        top, mid = max(gaps), median(gaps)
        verdict = {"idle": "ref", "learning": "shown"}.get(kind)
        if verdict is None:
            judged += 1
            ran = ran or kind == "running"
            ok = top < bar and (not idle or top <= max(idle)) and (mid < often or (bool(idle) and mid <= median(idle)))
            failed += not ok
            verdict = "PASS" if ok else "FAIL"
        out.append(f"MAIN-GAP-BAR case={name} mind={kind} windows={len(gaps)} max={top:.3f} median={mid:.3f} "
                   f"over1={sum(g >= 1 for g in gaps)} over3={sum(g >= bar for g in gaps)} {verdict}")
    run = f"MAIN-GAP-BAR run bar={bar:g}s-while-running idle-max={f'{max(idle):.3f}' if idle else 'none'}"
    if failed:
        code, verdict = 1, f"FAIL ({failed} of {judged})"
    elif ran:
        code, verdict = 0, "PASS"
    else:
        code, verdict = 2, "not measured (her mind never ran)"
    out.append(f"{run} {verdict}")
    shown = sum(len(gaps) for (_, kind), gaps in windows.items() if kind == "learning")
    out.append(f"MAIN-GAP-BAR blind: {'no clock on the lines' if untimed else f'{unseen:.0f} s with no window logged'}, "
               f"{endless} replies with no end logged, {shown} learning windows not judged"
               f"{'' if idle else ', no idle window to compare with'}; the simulator's CPU, not an iPhone")
    return out, code


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--bar", type=float, default=3.0)
    ap.add_argument("--often", type=float, default=1.0)
    args = ap.parse_args(argv)
    lines, code = verdicts(sys.stdin.read().splitlines(), args.bar, args.often)
    print("\n".join(lines))
    return code


if __name__ == "__main__":
    sys.exit(main())
