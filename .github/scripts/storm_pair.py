#!/usr/bin/env python3
"""crash-storm, the product bar's watch journey: a Watch simulator paired with the iPhone simulator the job runs on.

GitHub's macOS images often ship simulator pairs. If the iPhone is in one, its Watch is used; else an available Watch
simulator that is in no pair is paired with it (`xcrun simctl pair WATCH PHONE`), and the pair is made active. Writes
WATCH to $GITHUB_ENV. Prints one STORM-PAIR line (device names, no paths); STORM-NOT-MEASURED watch ... when no Watch
can be paired, and exits 0 so the other journeys run on.

    python3 storm_pair.py PHONE_UDID
"""
from __future__ import annotations

import json
import os
import subprocess
import sys


def simctl(*args: str) -> str:
    return subprocess.run(["xcrun", "simctl", *args], check=True, capture_output=True, text=True).stdout


def existing_pair(pairs: dict, phone: str) -> tuple[str, str] | None:
    """(pair id, watch udid) of the pair the phone is in, if any."""
    for pair_id, pair in pairs.items():
        if pair.get("phone", {}).get("udid") == phone and pair.get("watch", {}).get("udid"):
            return pair_id, pair["watch"]["udid"]
    return None


def free_watch(devices: dict, pairs: dict) -> tuple[str, str] | None:
    """(udid, name) of an available Watch simulator in no pair, newest watchOS first."""
    paired = {p.get("watch", {}).get("udid") for p in pairs.values()}
    found = []
    for runtime, items in devices.items():
        if "watchOS" not in runtime:
            continue
        version = tuple(int(x) for x in runtime.rsplit("watchOS-", 1)[-1].split("-") if x.isdigit())
        for d in items:
            if d.get("isAvailable") and d["udid"] not in paired:
                found.append((version, d["udid"], d["name"]))
    if not found:
        return None
    found.sort(key=lambda f: f[0], reverse=True)
    return found[0][1], found[0][2]


def main(argv: list[str] | None = None) -> int:
    argv = sys.argv[1:] if argv is None else argv
    phone = argv[0]
    listing = json.loads(simctl("list", "-j", "devices", "pairs"))
    pairs, devices = listing.get("pairs", {}), listing.get("devices", {})
    found = existing_pair(pairs, phone)
    how = "already paired"
    if found:
        pair_id, watch = found
    else:
        free = free_watch(devices, pairs)
        if not free:
            print("STORM-NOT-MEASURED watch: no available Watch simulator to pair with the iPhone")
            return 0
        watch = free[0]
        try:
            pair_id = simctl("pair", watch, phone).strip()
        except subprocess.CalledProcessError as error:
            print(f"STORM-NOT-MEASURED watch: simctl pair failed ({(error.stderr or '').strip()[:120]})")
            return 0
        how = "paired now"
    try:
        simctl("pair_activate", pair_id)
    except subprocess.CalledProcessError:
        pass  # already active
    names = {d["udid"]: d["name"] for items in devices.values() for d in items}
    print(f"STORM-PAIR {how}: {names.get(watch, 'Watch')} with {names.get(phone, 'iPhone')}")
    with open(os.environ.get("GITHUB_ENV", os.devnull), "a") as env:
        env.write(f"WATCH={watch}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
