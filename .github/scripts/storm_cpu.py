#!/usr/bin/env python3
"""crash-storm: which processes take the Mac's processor during the texting turns (storm_turns.sh).

    python3 storm_cpu.py LOG --watch PID   samples `ps` every 5 s into LOG until process PID is gone (or this is ended)
    python3 storm_cpu.py LOG               prints `STORM-CPU samples=N cores=N name=avg/max ...`, the busiest first

In percent of one core, summed per name. Names only, never a path: the logs are public. The app is `Amika`, the test
`...UITests-Runner` and `testmanagerd`, the simulator's drawing mostly `SimRenderServer` and `backboardd`. One process
holds both her mind and her drawing, so `Amika` alone cannot part those two.
"""
from __future__ import annotations

import argparse
import os
import subprocess
import sys
import time
from pathlib import Path

EVERY_S = 5
SHOWN = 8


def sample(text: str) -> dict[str, float]:
    """One `ps -Ao pcpu=,comm=` as percent per name (comm is a path on macOS, spaces allowed)."""
    out: dict[str, float] = {}
    for line in text.splitlines():
        part = line.strip().split(None, 1)
        if len(part) != 2:
            continue
        try:
            cpu = float(part[0].replace(",", "."))
        except ValueError:
            continue
        name = part[1].rsplit("/", 1)[-1].replace(" ", "-")[:40]
        out[name] = out.get(name, 0.0) + cpu
    return out


def summary(log: str) -> str:
    """The samples (split by a line "--") as one line; a name missing from a sample counts as 0 there."""
    samples = [s for s in map(sample, log.split("--\n")) if s]
    if not samples:
        return "STORM-NOT-MEASURED cpu: no sample was taken"
    names = {n for s in samples for n in s}
    mean = {n: sum(s.get(n, 0.0) for s in samples) / len(samples) for n in names}
    top = sorted(names, key=lambda n: (-mean[n], n))[:SHOWN]
    return (f"STORM-CPU samples={len(samples)} cores={os.cpu_count()} percent-of-one-core "
            + " ".join(f"{n}={mean[n]:.0f}/{max(s.get(n, 0.0) for s in samples):.0f}" for n in top))


def alive(pid: int) -> bool:
    try:
        os.kill(pid, 0)
    except OSError:
        return False
    return True


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("log", type=Path)
    ap.add_argument("--watch", type=int)
    a = ap.parse_args(argv)
    if a.watch is None:
        print(summary(a.log.read_text(errors="replace") if a.log.exists() else ""))
        return 0
    with a.log.open("w") as out:
        while alive(a.watch):
            got = subprocess.run(["ps", "-Ao", "pcpu=,comm="], capture_output=True, text=True, errors="replace")
            out.write(got.stdout + "--\n")
            out.flush()
            time.sleep(EVERY_S)
    return 0


if __name__ == "__main__":
    sys.exit(main())
