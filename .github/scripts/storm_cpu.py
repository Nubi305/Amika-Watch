#!/usr/bin/env python3
"""crash-storm: which processes take the Mac's processor during the texting turns (storm_turns.sh).

    python3 storm_cpu.py LOG --watch PID   samples `ps` every 5 s into LOG until process PID is gone (or this is ended)
    python3 storm_cpu.py LOG               prints `STORM-CPU samples=N cores=N name=avg/max ...`, the busiest first

In percent of one core, summed per name. Names only, never a path: the logs are public. The app is `Amika`, the test
`...UITests-Runner` and `testmanagerd`, the simulator's drawing mostly `SimRenderServer` and `backboardd`.

One process holds both her mind and her drawing, so up to STACKS_MAX times a run macOS's `sample` reads the app's own
threads for 1 s, from outside and with no change to the app, and each busy moment goes to what its stack was doing:
    STORM-THREADS at=HH:MM:SS took=S mind=N mind-waiting=N drawing=N test-looks=N other=N other-is="frame:N,..."
in percent of one thread's time; `took` is how long the look itself worked, beside the turns and never holding up `ps`.
`mind` is anything inside llama; `mind-waiting` the part of it where one of its threads spins for another (a thread the
Mac had no core for shows here); `drawing` SwiftUI, Core Animation and Core Graphics in the app; `test-looks` XCTest reading
the screen through accessibility. A thread that sleeps counts nowhere. `other-is` names the frames that `other` was in, so one that only sleeps is seen
for what it is. `sample` costs time itself: `at` (the Mac's clock, as the stage log's) and `took` say which turns.
"""
from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

EVERY_S = 5
SHOWN = 8
STACKS_EVERY_S, STACKS_MAX = 420, 3  # six looks that took up to 60 s each were a third of the turns (run 51255795556)
ROW = re.compile(r"^([ +!:|]*)(\d+) (.+)$")
IMAGE = re.compile(r"\(in ([^)]+)\)")
RUN_LOOP = re.compile(r"CFRunLoopRun")
ASLEEP = re.compile(r"^(mach_msg\w*|semaphore_\w*wait\w*|__psynch_\w*wait|__workq_kernreturn|__ulock_wait2?|__select|"
                    r"kevent\w*|__semwait_signal\w*|__sigsuspend\w*|read|__read_nocancel)\b")
DRAWS = {"SwiftUI", "SwiftUICore", "QuartzCore", "CoreGraphics", "RenderBox", "AttributeGraph"}
LOOKS = {"XCTAutomationSupport", "AXRuntime", "UIAccessibility", "AccessibilityUtilities", "UIKit.axbundle"}
KINDS = ("mind", "mind-waiting", "drawing", "test-looks", "other")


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


def doing(stack: list[str]) -> str | None:
    """What a thread was at, from its frames, outermost first; None when it slept."""
    if ASLEEP.search(stack[-1]):
        return None
    # Every moment of the main thread is inside SwiftUI's main and the run loop: only what the loop called tells.
    loop = max((i for i, f in enumerate(stack) if RUN_LOOP.search(f)), default=-1)
    images = {m[1] for f in stack[loop + 1:] if (m := IMAGE.search(f))}
    if "llama" in images:
        return "mind-waiting" if "ggml_barrier" in stack[-1] else "mind"
    return "test-looks" if images & LOOKS else "drawing" if images & DRAWS else "other"


def threads(report: str, others: dict[str, float] | None = None) -> dict[str, float] | None:
    """`sample`'s call graph as percent of one thread's time per kind (`mind` holds `mind-waiting`); None: no graph.
    `others` takes the same for each frame that counted as `other`."""
    graph = report.partition("Call graph:\n")[2].partition("\nTotal number in stack")[0]
    rows = [(len(m[1]), int(m[2]), m[3]) for m in map(ROW.match, graph.splitlines()) if m]
    looks = max((n for _, n, what in rows if what.startswith("Thread_")), default=0)
    if not looks:
        return None
    busy = dict.fromkeys(KINDS, 0)
    path: list[tuple[int, str]] = []
    for i, (depth, count, what) in enumerate(rows):
        while path and path[-1][0] >= depth:
            path.pop()
        path.append((depth, what))
        inside = 0  # the samples of the frames it called: the rest ended here
        level = None
        for below, n, _ in rows[i + 1:]:
            if below <= depth:
                break
            level = below if level is None else level
            inside += n if below == level else 0
        if count > inside and (kind := doing([w for _, w in path])):
            busy[kind] += count - inside
            if kind == "other" and others is not None:
                frame = re.split(r"  \(in |\s+\+", what)[0].replace('"', "'").replace(",", ";")[:50]
                others[frame] = others.get(frame, 0.0) + 100 * (count - inside) / looks
    busy["mind"] += busy["mind-waiting"]
    return {k: 100 * n / looks for k, n in busy.items()}


def app_pid(text: str) -> int | None:
    """The simulator's Amika in `ps -Ao pid=,comm=`."""
    m = re.search(r"^\s*(\d+)\s+/.*CoreSimulator.*/Amika\.app/Amika$", text, re.M)
    return int(m[1]) if m else None


def stacks() -> str:
    """One look into the app's threads as a STORM-THREADS line. The report itself holds paths, so it is not kept."""
    try:
        ps = subprocess.run(["ps", "-Ao", "pid=,comm="], capture_output=True, text=True, errors="replace")
        pid = app_pid(ps.stdout)
        if pid is None:
            return "STORM-NOT-MEASURED threads: the app is not running"
        at, began = time.strftime("%H:%M:%S"), time.monotonic()
        others: dict[str, float] = {}
        with tempfile.TemporaryDirectory() as folder:
            out = Path(folder) / "sample.txt"
            subprocess.run(["nice", "-n", "19", "sample", str(pid), "1", "50", "-mayDie", "-file", str(out)],
                           capture_output=True, timeout=60)
            found = threads(out.read_text(errors="replace"), others) if out.exists() else None
    except (OSError, subprocess.SubprocessError) as error:
        return f"STORM-NOT-MEASURED threads: {type(error).__name__}"
    if found is None:
        return "STORM-NOT-MEASURED threads: sample gave no call graph"
    most = ",".join(f"{frame}:{others[frame]:.0f}" for frame in sorted(others, key=lambda f: (-others[f], f))[:6])
    return (f"STORM-THREADS at={at} took={time.monotonic() - began:.0f} " + " ".join(f"{k}={found[k]:.0f}" for k in KINDS)
            + f' other-is="{most}"')


def writing(log: str) -> str | None:
    """The mean of the looks during which her mind was at work."""
    looks = [{k: int(v) for k, v in re.findall(r" ([a-z-]+)=(\d+)(?= |$)", line)}
             for line in log.splitlines() if line.startswith("STORM-THREADS at=")]
    hers = [x for x in looks if x["mind"] > 0]
    if not hers:
        return None
    return (f"STORM-THREADS while-she-writes looks={len(hers)} of {len(looks)} "
            + " ".join(f"{k}={sum(x[k] for x in hers) / len(hers):.0f}" for k in KINDS))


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
        log = a.log.read_text(errors="replace") if a.log.exists() else ""
        print(summary(log))
        for line in log.splitlines():
            if line.startswith(("STORM-THREADS", "STORM-NOT-MEASURED threads")):
                print(line)
        print(writing(log) or "STORM-NOT-MEASURED threads: no look caught her mind at work")
        return 0
    looked, due = 0, time.monotonic() + 60
    done: list[str] = []
    look: threading.Thread | None = None
    with a.log.open("w") as out:
        while alive(a.watch):
            got = subprocess.run(["ps", "-Ao", "pcpu=,comm="], capture_output=True, text=True, errors="replace")
            out.write(got.stdout + "--\n")
            out.flush()
            while done:
                out.write(done.pop(0) + "\n")
            if looked < STACKS_MAX and time.monotonic() >= due and (look is None or not look.is_alive()):
                looked, due = looked + 1, time.monotonic() + STACKS_EVERY_S
                look = threading.Thread(target=lambda: done.append(stacks()), daemon=True)  # `ps` goes on meanwhile
                look.start()
            time.sleep(EVERY_S)
    return 0


if __name__ == "__main__":
    sys.exit(main())
