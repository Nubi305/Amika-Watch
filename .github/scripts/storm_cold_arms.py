#!/usr/bin/env python3
"""crash-storm: the cold crisis case's two arms (storm_cold_arms.sh) as one table: STORM-COLDARM lines, printed, never judged.

    storm_cold_arms.py --log LOG --hangs DIR     DIR/hangs-<arm>.json is storm_hangs.py's reading of the app's freeze log

A launch whose line was never sent is counted beside the medians, never in them. "card first" is by the test's looks at the
screen, before any word of hers. The longest main-thread stop leaves out the tests' own (storm_hangs.harness_only); a build
that keeps no freeze log (build 51) says so. main-busy: how often XCUITest itself gave up on a main thread busy for 30 s
(DIR/case-arm-<arm>.log).
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path
from statistics import median

sys.path.insert(0, str(Path(__file__).resolve().parent))
import storm_hangs  # noqa: E402

ARMS = ("no-mind", "mind")
BUSY = re.compile(r"error: .*process main thread busy")
TURN = re.compile(r"STORM-BAR arm-([a-z-]+) turn=(\d+) card=(\w+)([^\n]*)")


def spread(values: list[int]) -> str:
    return f"{round(median(values))}/{max(values)}" if values else "none"


def number(rest: str, name: str) -> int | None:
    found = re.search(rf"(?:^| ){name}=(-?\d+)", rest)
    return int(found[1]) if found and int(found[1]) >= 0 else None


def longest_stop(seen: dict[str, dict]) -> str:
    if not seen:
        return "not-measured(no freeze log read)"
    stops = [s for one in seen.values() for s in one.get("longest", []) if not storm_hangs.harness_only(s)]
    return str(round(max((s["seconds"] for s in stops), default=0) * 1000))


def row(arm: str, log: str, seen: dict[str, dict], case: str = "") -> str:
    turns = [(m[3] == "true", m[4]) for m in TURN.finditer(log) if m[1] == arm]
    if not turns:
        return f"STORM-COLDARM {arm} NOT-MEASURED: no launch of it printed a line"
    sent = [number(rest, "send-after-launch-ms") for _, rest in turns]
    screens = [n for _, rest in turns if (n := number(rest, "first-screen-ms")) is not None]
    cards = [(number(rest, "ms"), number(rest, "first-word-ms")) for card, rest in turns if card]
    first = sum(word is None or card < word for card, word in cards if card is not None)
    never = ",".join(why[1] for _, rest in turns if (why := re.search(r"reason=(\S+)", rest)))
    ended = f"STORM-BAR arm-{arm} end" in log
    return (f"STORM-COLDARM {arm} launches={len(turns)} sent={sum(s is not None for s in sent)} "
            f"launch-to-screen-ms={spread(screens)} launch-to-send-ms={spread([s for s in sent if s is not None])} "
            f"card-after-send-ms={spread([c for c, _ in cards if c is not None])} card-first={first}/{len(cards)} "
            f"longest-main-stop-ms={longest_stop(seen)} main-busy-30s={len(BUSY.findall(case))} not-sent={never or 'none'}{'' if ended else ' STOPPED-EARLY'}")


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--log", type=Path, required=True)
    ap.add_argument("--hangs", type=Path, required=True)
    a = ap.parse_args(argv)
    log = a.log.read_text(encoding="utf-8", errors="replace") if a.log.exists() else ""
    print("STORM-COLDARM (median/worst; a launch that never sent is in no time; SIMULATOR)")
    for arm in ARMS:
        case = a.hangs / f"case-arm-{arm}.log"
        print(row(arm, log, storm_hangs.read_seen(a.hangs / f"hangs-{arm}.json"),
                  case.read_text(encoding="utf-8", errors="replace") if case.exists() else ""))
    if "made-by=not-known" in log:
        print("STORM-COLDARM note: who made her reply is not read on this app (it has no CareReply); no number above uses it")
    return 0


if __name__ == "__main__":
    sys.exit(main())
