#!/usr/bin/env python3
"""The xcodebuild test picks for one shard of the iPhone UI tests (ci.yml, the apple job): phone_shards.py SHARD

  dynamic  only the classes in $SLOW (the slow ones, D-170 era: DynamicTypeUITests and the like)
  rest     every other class whose name starts with A-L
  late     every other class whose name starts with M-Z

Why three (ci-green): "rest" (every class but $SLOW) ran into its 115-minute step on every full run on the lead from
2026-12-05 (job 145728385830) to 2026-12-18 (run 50387419750), and reached only the classes A-E: the UI tests had
grown past one shard. The class names come from the test sources, so a new class lands in a shard by itself, and
"rest" skips (rather than lists) what the others run: a class this reader misses still runs, in "rest".
"""
from __future__ import annotations

import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
UI = ROOT / "AmikaPhoneUITests"
TARGET = "AmikaPhoneUITests"
CLASS = re.compile(r"^\s*(?:final\s+)?class\s+([A-Za-z0-9_]+)\s*:\s*XCTestCase\b", re.M)
SHARDS = ("dynamic", "rest", "late")


def classes(folder: Path = UI) -> list[str]:
    found: set[str] = set()
    for f in folder.glob("*.swift"):
        found.update(CLASS.findall(f.read_text(encoding="utf-8")))
    return sorted(found)


def is_late(name: str) -> bool:
    return name[:1].upper() >= "M"


def picks(shard: str, slow: list[str], every: list[str]) -> list[str]:
    late = [c for c in every if is_late(c) and c not in slow]
    if shard == "dynamic":
        return [f"-only-testing:{TARGET}/{c}" for c in slow]
    if shard == "late":
        return [f"-only-testing:{TARGET}/{c}" for c in late]
    if shard == "rest":
        return [f"-skip-testing:{TARGET}/{c}" for c in slow + late]
    raise SystemExit(f"unknown shard {shard!r}: one of {', '.join(SHARDS)}")


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__, file=sys.stderr)
        return 2
    slow = os.environ.get("SLOW", "").split()
    if not slow:
        print("SLOW is empty", file=sys.stderr)
        return 2
    print(" ".join(picks(argv[1], slow, classes())))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
