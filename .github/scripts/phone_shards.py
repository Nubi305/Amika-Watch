#!/usr/bin/env python3
"""The xcodebuild test picks for one shard of the iPhone UI tests (ci.yml, the apple job): phone_shards.py SHARD

  dynamic  the classes in $SLOW (DynamicTypeUITests and the like), plus what the packing below gives it
  rest     every class no other shard lists (it skips theirs, so a class this reader misses still runs here)
  late     a share of the other classes, by their minutes
  more     a share of the other classes, by their minutes

Why by minutes (ci-green): "rest" (every class but $SLOW) ran into its 115-minute step on every full run on the lead
from 2026-12-05 (job 145728385830) to 2026-12-18 (run 50387419750) and reached only the classes A-E. Split A-L/M-Z
in run 50428334251, "late" (M-Z) took 97 minutes of tests in its 115 and "rest" (A-L) ran out again in
EasySetupUITests (47 minutes and not done): the classes differ in length by 100 times, so a split by name cannot be
even. MINUTES holds each class's minutes as that run measured them (both tries of a failing test count, as they
did there); a class it lacks counts DEFAULT. Classes are packed largest first into the shard with the fewest
minutes, $SLOW's minutes starting in "dynamic". With the classes of 2026-12-19 the four hold 65 to 70 minutes each; the step's limit is 115.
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
SHARDS = ("dynamic", "rest", "late", "more")
DEFAULT = 5.0

# Minutes per class in run 50428334251 (apple dynamic, rest and late), retries included. EasySetupUITests: 47.4 for
# the 7 of its 13 tests that ran before the step stopped, so 70 is a guess; the 7 classes after it in "rest"
# (FirstEvening .. Look) had not run: DEFAULT, 5 minutes each.
MINUTES: dict[str, float] = {
    "AliveBlinkUITests": 1.5, "AliveBodyUITests": 2.3, "AuditEvidenceUITests": 18.8, "CrisisUITests": 7.4,
    "DeleteAllUITests": 1.5, "DesignUITests": 3.2, "DeviceDayUITests": 2.3, "DiagnosticsUITests": 2.1,
    "DigestReplyUITests": 0.6, "EasySetupUITests": 70.0,
    "DynamicTypeUITests": 11.4, "PairingUITests": 2.2, "PhoneWiringUITests": 10.6,
    "MemoryUITests": 20.8, "MindDownloadUITests": 15.8, "NeedsYouUITests": 1.2, "OnboardingUITests": 14.7,
    "PhoneHandsUITests": 2.6, "PhoneHomeUITests": 12.5, "PhoneInteractionUITests": 0.5, "PhoneLabUITests": 3.1,
    "PhonePetUITests": 0.9, "PocketUITests": 3.3, "ResilienceUITests": 2.0, "SettingsGroupsUITests": 12.1,
    "SparksUITests": 0.6, "StreamingUITests": 1.3, "WaysInUITests": 5.3,
    # Every test in these skipped itself in that run (well under a minute each).
    "ArtProofUITests": 0.1, "PhoneWatchReplyUITests": 0.1, "ReduceMotionUITests": 0.1,
}


def classes(folder: Path = UI) -> list[str]:
    found: set[str] = set()
    for f in folder.glob("*.swift"):
        found.update(CLASS.findall(f.read_text(encoding="utf-8")))
    return sorted(found)


def minutes(name: str) -> float:
    return MINUTES.get(name, DEFAULT)


def pack(slow: list[str], every: list[str]) -> dict[str, list[str]]:
    """Each shard's classes. Ties go to the earlier shard and equal minutes by name, so the packing is the same on
    every runner."""
    bins: dict[str, list[str]] = {s: [] for s in SHARDS}
    load = {s: 0.0 for s in SHARDS}
    for c in slow:
        bins["dynamic"].append(c)
        load["dynamic"] += minutes(c)
    for c in sorted((c for c in every if c not in slow), key=lambda c: (-minutes(c), c)):
        shard = min(SHARDS, key=lambda s: (load[s], SHARDS.index(s)))
        bins[shard].append(c)
        load[shard] += minutes(c)
    return bins


def picks(shard: str, slow: list[str], every: list[str]) -> list[str]:
    if shard not in SHARDS:
        raise SystemExit(f"unknown shard {shard!r}: one of {', '.join(SHARDS)}")
    bins = pack(slow, every)
    if shard == "rest":
        others = [c for s in SHARDS if s != "rest" for c in bins[s]]
        return [f"-skip-testing:{TARGET}/{c}" for c in sorted(others)]
    return [f"-only-testing:{TARGET}/{c}" for c in bins[shard]]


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
