#!/usr/bin/env python3
"""crash-storm (docs/briefs/crash-storm.md, item 5): judges a soak run of 200 turns from its log.

Reads `STORM-TURN n kind alive=.. answered=.. ms=..` (StormRealPathUITests) and `STORM-FOOTPRINT turn n mb X`
(storm_footprint.sh, sampled at turns 1, 50, 100 and 200). Prints the numbers on STORM-SOAK lines and fails when:
- the app's memory grew more than GROWTH_MB from turn 50 to the last sample (turn 1 to 50 is her mind loading);
- her short turns got slower: the median of the last 50 short or emoji turns over SLOWDOWN x the first 50's;
- a turn crashed, or fewer turns ran than asked.

    python3 storm_soak.py LOG [--turns 200]
"""
from __future__ import annotations

import argparse
import re
import statistics
import sys
from pathlib import Path

GROWTH_MB = 150.0
SLOWDOWN = 2.0
SLACK_MS = 1500  # a fast turn's noise: 0.4 s to 0.9 s is not a slowdown
TURN = re.compile(r"STORM-TURN (\d+) (\S+) alive=(\w+) answered=(\w+) ms=(\d+)")
FOOT = re.compile(r"STORM-FOOTPRINT turn (\d+) mb ([\d.]+)")


def judge(text: str, turns: int) -> tuple[list[str], bool]:
    runs = [(int(n), kind, alive == "true", answered == "true", int(ms)) for n, kind, alive, answered, ms in TURN.findall(text)]
    feet = {int(n): float(mb) for n, mb in FOOT.findall(text)}
    lines, ok = [], True
    lines.append("footprint " + (" ".join(f"turn{n}={mb:.0f}MB" for n, mb in sorted(feet.items())) or "not measured"))
    crashed = [r for r in runs if not r[2]]
    if crashed:
        ok = False
        lines.append(f"FAIL {len(crashed)} turn(s) crashed, first at turn {crashed[0][0]}")
    if len(runs) < turns:
        ok = False
        lines.append(f"FAIL {len(runs)} of {turns} turns ran")
    later = [n for n in feet if n > 50]
    if 50 in feet and later:
        growth = feet[max(later)] - feet[50]
        verdict = "ok" if growth <= GROWTH_MB else "FAIL"
        ok &= verdict == "ok"
        lines.append(f"{verdict} memory growth turn50->turn{max(later)} {growth:+.0f}MB (bound {GROWTH_MB:.0f}MB)")
    else:
        ok = False
        lines.append("FAIL memory growth not measured (no footprint at turn 50 and after)")
    quick = [r[4] for r in runs if r[1] in ("short", "emoji") and r[3]]
    if len(quick) >= 20:
        head, tail = quick[: len(quick) // 4], quick[-(len(quick) // 4):]
        first, last = statistics.median(head), statistics.median(tail)
        verdict = "ok" if last <= first * SLOWDOWN + SLACK_MS else "FAIL"
        ok &= verdict == "ok"
        lines.append(f"{verdict} short-turn median first={first:.0f}ms last={last:.0f}ms (bound {SLOWDOWN}x + {SLACK_MS}ms)")
    else:
        lines.append(f"slowdown not judged: {len(quick)} answered short turns (20 needed)")
    unanswered = sum(1 for r in runs if r[2] and not r[3])
    lines.append(f"turns={len(runs)} unanswered={unanswered} slowest-ms={max((r[4] for r in runs), default=0)}")
    return lines, ok


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("log", type=Path)
    parser.add_argument("--turns", type=int, default=200)
    args = parser.parse_args(argv)
    try:
        text = args.log.read_text(errors="replace")
    except OSError:
        print("STORM-SOAK FAIL no log: the soak did not run")
        return 1
    lines, ok = judge(text, args.turns)
    for line in lines:
        print(f"STORM-SOAK {line}")
    print(f"STORM-SOAK {'passed' if ok else 'failed'}")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
