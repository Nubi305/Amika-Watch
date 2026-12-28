#!/usr/bin/env python3
"""release-gate: how long the app's main thread stopped during release-screens' iPhone passes (the lead, 2026-12-22).

    storm_hangs.py watch --data DIR --seen FILE        copies the app's own freeze log out of the simulator's data
                                                       folder every 2 s, until it is ended (storm_shots.sh)
    storm_hangs.py report --seen FILE --log LOG [--records docs/releases]   the SCREENS-HANGS lines
    storm_hangs.py each --seen FILE                    every launch's kept stops, by the clock (the crisis cases)

The app writes each launch's main-thread stops of 250 ms or more to CrashShield/freezes.json (AmikaCore FreezeLog) and
the next launch writes over it, so it is read while the tests run; the newest reading of each launch is kept.

A shared Mac makes 250 ms stops by itself, so their count is printed and decides nothing: the person's own phone
decides that through her checkup. What fails: a stop of 2 s or more, the launch's too; a longest stop over twice the last shipped
build's on the same kind of Mac (its record's `longest hang`); no freeze log read at all. With no such number it says
"no baseline". The launch itself, before the main run loop's first turn, is no hang to the app (FreezeLog.isLaunch):
it is printed apart and is not in the comparison with the last build.

The tests read the app's screen on the app's own main thread, and that can stop it: run 51317083583's 14797 ms were
XCTAutomationSupport writing its log. Such a stop is set aside (`harness_only`), printed whole, and never the launch's.
Code names only: nothing the person said can be in a freeze log.
"""
from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
import time
from pathlib import Path

LIMIT_MS = 2000
FLOOR_MS = 250     # the app logs nothing shorter, so a last build with no stop at all counts as this
WORSE = 2
LAUNCH_S = 0.1     # FreezeLog.isLaunch
WHERE = "Containers/Data/Application/*/Library/Application Support/CrashShield/freezes.json"
FIELD = re.compile(r"^(\d+) ms on (.+)$")
MACHINE = re.compile(r"STORM-MACHINE when=\S+ threads=\d+ prompt-tps=\S+ reply-tps=([\d.]+)")


HARNESS = "XCTAutomationSupport"
KEPT = 4           # FreezeLog.kept: the longest stops the app keeps of one launch
INNERMOST = 14     # FreezeSample.innermost: past these only the app's own frames are kept
FRAME = re.compile(r"^(\d+) (\S+)(?: (.*))?$")
# Every main thread's stack begins in the app's own main (its $main under it): where it started, not what it was doing.
ENTRY = re.compile(r"^(?:main|_main|\S*\$main\S*)(?: \+0x[0-9a-f]+)?$")


def own(frame: str) -> bool:
    """The app's own code: its image, her mind's library (embedded in it), whatever the app kept past the innermost frames (it keeps only its own there), and
    a frame whose image nobody could name. Its entry point is not counted."""
    m = FRAME.match(frame)
    if not m:
        return True
    ours = m[2].startswith("Amika") or m[2] in ("llama", "unknown") or int(m[1]) >= INNERMOST
    return ours and not ENTRY.match(m[3] or "")


def harness_only(stop: dict) -> bool:
    """Every look the app took at this stop shows the tests' own automation at work, and no code of the app's."""
    samples = stop.get("samples") or []
    return stop["startedAt"] >= LAUNCH_S and bool(samples) and all(
        any((m := FRAME.match(f)) and m[2] == HARNESS for f in s["frames"]) and not any(own(f) for f in s["frames"])
        for s in samples)


def whole(stop: dict) -> str:
    """One stop's last sample, every frame the app kept."""
    sample = stop["samples"][-1] if stop.get("samples") else None
    return (f'{round(stop["seconds"] * 1000)} ms, {stop["startedAt"]:.1f} s after launch, '
            + (f'main thread {sample["after"]:.1f} s into it: ' + " < ".join(sample["frames"]) if sample else "over before the app looked"))


def read_seen(path: Path) -> dict[str, dict]:
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}


def look(data: Path, seen: dict[str, dict]) -> bool:
    """Every freeze log there now, by the launch it is of. The newest reading wins: the app takes a stop back when it
    turns out that it was suspended."""
    changed = False
    for path in data.glob(WHERE):
        try:
            found = json.loads(path.read_text(encoding="utf-8"))
            launch, log = f"{float(found['launchedAt']):.3f}", dict(found["log"])
        except (OSError, ValueError, KeyError, TypeError):
            continue  # being written, or no freeze log: the next look has it
        changed |= seen.get(launch) != log
        seen[launch] = log
    return changed


def watch(data: Path, path: Path) -> None:
    seen = read_seen(path)
    while True:
        if look(data, seen):
            part = path.with_suffix(".part")
            part.write_text(json.dumps(seen), encoding="utf-8")
            part.replace(path)
        time.sleep(2)  # pacing: the app writes at most every few seconds


def mac() -> str:
    """The kind of Mac: its processor and how many cores it was given."""
    try:
        said = [subprocess.run(["sysctl", "-n", name], capture_output=True, text=True, check=True).stdout.strip()
                for name in ("machdep.cpu.brand_string", "hw.ncpu")]
    except (OSError, subprocess.SubprocessError):
        return "unknown"
    return f"{said[0]}, {said[1]} cores".replace('"', "")


def baseline(records: Path) -> tuple[int, str, int] | str:
    """(ms, kind of Mac, build) of the last shipped build, or why there is none."""
    try:
        import release_check
    except ImportError:
        return "this commit has no release records"
    shipped = [r for r in release_check.load(records) if r.verdict in ("SHIP", "BASELINE")]
    if not shipped:
        return "no shipped build has a release record"
    said = FIELD.match(shipped[0].fields.get("longest hang", ""))
    return (int(said[1]), said[2], shipped[0].build) if said else f"build {shipped[0].build}'s record has no longest hang"


def report(seen: dict[str, dict], log: str, here: str, last: tuple[int, str, int] | str) -> list[str]:
    stops = [stop for one in seen.values() for stop in one.get("longest", [])]
    aside = [s for s in stops if harness_only(s)]
    launches = [s for s in stops if s["startedAt"] < LAUNCH_S]
    launch = round(max((s["seconds"] for s in launches), default=0) * 1000)
    longest = max((s for s in stops if s["startedAt"] >= LAUNCH_S and s not in aside), key=lambda s: s["seconds"], default=None)
    ms = round(longest["seconds"] * 1000) if longest else 0
    if isinstance(last, tuple) and last[1] != here:
        last = f"build {last[2]}'s was measured on another kind of Mac ({last[1]})"
    why = []
    if not seen:
        why.append("the app's freeze log was never read")
    if ms >= LIMIT_MS:
        why.append(f"the main thread stopped for {ms} ms, the limit is {LIMIT_MS}")
    if launch >= LIMIT_MS:
        why.append(f"the launch stopped the main thread for {launch} ms, the limit is {LIMIT_MS}")
    for one in seen.values():
        kept = one.get("longest", [])
        if len(kept) >= KEPT and any(s in aside for s in kept) and min(s["seconds"] for s in kept) * 1000 >= LIMIT_MS:
            why.append(f"the tests' own stops fill a launch's list of the {KEPT} longest, so one of the app's of {LIMIT_MS} ms may be missing from it")
    if isinstance(last, tuple) and ms > WORSE * max(last[0], FLOOR_MS):
        why.append(f"{ms} ms is over twice build {last[2]}'s {last[0]} ms on the same kind of Mac")
    speeds = MACHINE.findall(log)
    said = f"{last[0]} ms, build {last[2]}" if isinstance(last, tuple) else f"no baseline: {last}"
    lines = [f'SCREENS-HANGS result={"fail" if why else "pass"} over-250ms={sum(o.get("count", 0) for o in seen.values())} '
             f'longest-ms={ms} launch-ms={launch} launches={len(seen)} set-aside={len(aside)} '
             f'mac="{here}" reply-tps={"/".join(speeds) or "not-measured"} baseline="{said}"']
    lines += [f"SCREENS-HANGS-FAIL {w}" for w in why]
    if longest:
        lines.append(f"SCREENS-HANGS-LONGEST {whole(longest)}")
    lines += [f"SCREENS-HANGS-ASIDE the tests' own, no code of the app's in it: {whole(s)}" for s in aside]
    return lines


def each(seen: dict[str, dict]) -> list[str]:
    """One launch a line, by the Mac's clock: every stop the app kept of it (its KEPT longest), with every frame. Printed,
    never judged: past those the app only counts, so this list never proves that no other stop was in a given second."""
    lines = []
    for launch, log in sorted(seen.items(), key=lambda one: float(one[0])):
        at = time.strftime("%H:%M:%S", time.localtime(float(launch)))
        lines.append(f'STORM-HANGS launch={at} over-250ms={log.get("count", 0)} listed={len(log.get("longest", []))}')
        lines += [f'STORM-HANGS launch={at} by={"tests" if harness_only(s) else "launch" if s["startedAt"] < LAUNCH_S else "app"} {whole(s)}'
                  for s in log.get("longest", [])]
    return lines or ["STORM-HANGS NOT-MEASURED: the app's freeze log was never read"]


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("command", choices=("watch", "report", "each"))
    ap.add_argument("--data", type=Path)
    ap.add_argument("--seen", type=Path, required=True)
    ap.add_argument("--log", type=Path)
    ap.add_argument("--records", type=Path, default=Path("docs/releases"))
    a = ap.parse_args(argv)
    if a.command == "watch":
        watch(a.data, a.seen)
    if a.command == "each":
        print("\n".join(each(read_seen(a.seen))))
        return 0
    log = a.log.read_text(encoding="utf-8", errors="replace") if a.log and a.log.exists() else ""
    print("\n".join(report(read_seen(a.seen), log, mac(), baseline(a.records))))
    return 0


if __name__ == "__main__":
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    sys.exit(main())
