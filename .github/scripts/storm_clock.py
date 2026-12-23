#!/usr/bin/env python3
"""crash-storm: the run's Mac goes to a time zone where it is morning, before the simulators boot (they follow the Mac's).

GitHub's Macs are on UTC and a run starts at any hour. From 23:00 to 07:00 it is Amika's quiet hours (Settings.swift
QuietHours, on by default): she writes and does not speak. Run 51255795556 ran at 06:00 and its voice journey failed with
"no voice", none of its 88 turns spoken; run 51137359054, at 20:00 to 22:00 with the same harness and voice code, spoke.
A journey never depends on the hour it was started (R-024), so every run has the same morning.

    sudo is used for `systemsetup` (GitHub's Macs allow it). Prints one line:
    STORM-CLOCK zone=<city> hour=<HH> utc=<HH>    or    STORM-NOT-MEASURED clock: ...    Exits 0 either way.
"""
from __future__ import annotations

import subprocess
import sys
import time
from datetime import datetime, timezone
from zoneinfo import ZoneInfo

TAKES_S = 60  # the longest wait for the Mac to say the new hour
EARLIEST = 8  # with a job's six hours at most, it ends well before 23:00
# West to east, no two neighbours more than three hours apart: at any moment one of them is in its morning.
ZONES = ("Pacific/Honolulu", "America/Los_Angeles", "America/Denver", "America/Chicago", "America/New_York", "America/Sao_Paulo",
         "Atlantic/Azores", "Europe/London", "Europe/Paris", "Africa/Johannesburg", "Asia/Dubai", "Asia/Karachi", "Asia/Dhaka",
         "Asia/Bangkok", "Asia/Shanghai", "Asia/Tokyo", "Australia/Brisbane", "Pacific/Auckland")


def morning(now: datetime) -> str:
    """The zone where the local hour is the earliest from EARLIEST on."""
    return min(ZONES, key=lambda z: (now.astimezone(ZoneInfo(z)).hour - EARLIEST) % 24)


def main() -> int:
    now = datetime.now(timezone.utc)
    zone = morning(now)
    subprocess.run(["sudo", "systemsetup", "-settimezone", zone], capture_output=True, text=True)
    # Asked of a new process each time: this one may hold the zone it began with. The Mac takes the zone a moment after
    # the command: run 51317085668 said "did not take the zone" on Macs whose app then logged that zone's hour.
    until = time.monotonic() + TAKES_S
    while True:
        there = datetime.now(timezone.utc).astimezone(ZoneInfo(zone))
        hour = subprocess.run(["date", "+%H"], capture_output=True, text=True).stdout.strip()
        if hour == f"{there.hour:02}" or time.monotonic() >= until:
            break
        time.sleep(1)
    if hour != f"{there.hour:02}":
        print(f"STORM-NOT-MEASURED clock: the Mac did not take the zone {zone} (its hour is {hour}); between 23 and 07 she does not speak")
    else:
        print(f"STORM-CLOCK zone={zone} hour={hour} utc={now.hour:02}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
