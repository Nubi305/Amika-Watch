#!/usr/bin/env python3
"""crash-storm: which processes take the Mac's processor during the texting turns (storm_turns.sh), and while she reads.

    storm_cpu.py LOG --watch PID [--looks N]  a line every 3 s into LOG until process PID is gone (or this is ended)
    storm_cpu.py LOG                          prints `STORM-CPU samples=N cores=N name=avg/max ...`, the busiest first
    storm_cpu.py LOG --stages STAGES          prints STORM-READING, from LOG and the app's stage log (storm_stages.py)

In percent of one core over those 3 s (processor time from one `ps` to the next, not its slow average), summed per name.
Names only, never a path: the logs are public. The app is `Amika`, the test `...UITests-Runner` and `testmanagerd`, the
simulator's drawing mostly `SimRenderServer` and `backboardd`, the Mac's own log `logd` and `diagnosticd`.

While her engine reads (engine-in to first-token; `cold` a prompt of COLD_TOKENS or more, `warm` a shorter one, `ahead` her
prefix before any message), each cold or ahead read by itself and the warm ones together:
    STORM-READING cold turn=N at=HH:MM:SS s=<s> looks=N cores=N engine-threads=N app=avg/max app-busy-threads=avg/max others="name:avg,..."
`engine-threads` is what the app gave her engine (its own mark), `app-busy-threads` how many of the app's threads were over
BUSY percent (`ps -M`). Fewer than the engine's: it was not computing, or had no core. `looks=0`: too short to be seen.

One process holds both her mind and her drawing, so up to LOOKS times a run, when the app is busy, macOS's `sample` reads its
threads for 1 s, from outside and with no change to the app, and each busy moment goes to what its stack was doing:
    STORM-THREADS at=HH:MM:SS took=S mind=N mind-waiting=N drawing=N test-looks=N other=N other-is="frame:N,..."
in percent of one thread's time; `took` is how long the look itself worked, beside the turns and never holding up `ps`.
`mind` is anything inside llama; `mind-waiting` the part of it where one of its threads spins for another (a thread the
Mac had no core for shows here); `drawing` SwiftUI, Core Animation and Core Graphics in the app; `test-looks` XCTest reading
the screen through accessibility. A thread that sleeps counts nowhere. `other-is` names the frames that `other` was in, so one that only sleeps is seen
for what it is. `sample` costs time itself: `at` (the Mac's clock, as the stage log's) and `took` say which turns. It names the
frames after its second, not before (no -mayDie): run 51317085668 lost 5 of 6 looks to 60 s of naming first.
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

sys.path.insert(0, str(Path(__file__).resolve().parent))
import storm_stages  # noqa: E402

EVERY_S = 3
SHOWN = 8
BUSY = 15  # percent of a core: a thread at work, not one that wakes now and then
COLD_TOKENS = 1000
APP = "Amika"
LOOKS, LOOK_EVERY_S, LOOK_LIMIT_S = 2, 420, 240  # six looks that took up to 60 s each were a third of the turns (run 51255795556)
LOOK_WHEN = 120  # percent: over one core in the app is her engine, not her drawing
LINE = re.compile(r"^CPU at=(\d\d):(\d\d):(\d\d\.\d) s=([\d.]+) threads=(\d+|none) (.*)$", re.M)
THREAD = re.compile(r"^\s*(?:\S+\s+)?\d+\s+(?:\S+\s+)?(\d+[.,]\d+)\s+[A-Z]\S*\s")  # [USER] PID [TT] %CPU STAT ...
ROW = re.compile(r"^([ +!:|]*)(\d+) (.+)$")
IMAGE = re.compile(r"\(in ([^)]+)\)")
RUN_LOOP = re.compile(r"CFRunLoopRun")
ASLEEP = re.compile(r"^(mach_msg\w*|semaphore_\w*wait\w*|__psynch_\w*wait|__workq_kernreturn|__ulock_wait2?|__select|"
                    r"kevent\w*|__semwait_signal\w*|__sigsuspend\w*|read|__read_nocancel)\b")
DRAWS = {"SwiftUI", "SwiftUICore", "QuartzCore", "CoreGraphics", "RenderBox", "AttributeGraph"}
LOOKS = {"XCTAutomationSupport", "AXRuntime", "UIAccessibility", "AccessibilityUtilities", "UIKit.axbundle"}
KINDS = ("mind", "mind-waiting", "drawing", "test-looks", "other")


def seconds(text: str) -> float:
    """`ps`'s processor time (M:SS.cc on macOS, HH:MM:SS elsewhere) in seconds."""
    total = 0.0
    for part in text.replace(",", ".").split(":"):
        total = total * 60 + float(part)
    return total


def times(text: str) -> dict[int, tuple[str, float]]:
    """`ps -Ao pid=,time=,comm=`: per process its name and processor time (comm is a path on macOS, spaces allowed)."""
    out: dict[int, tuple[str, float]] = {}
    for line in text.splitlines():
        part = line.strip().split(None, 2)
        try:
            out[int(part[0])] = (part[2].rsplit("/", 1)[-1].replace(" ", "-").replace("=", "-")[:40], seconds(part[1]))
        except (ValueError, IndexError):
            continue
    return out


def used(before: dict[int, tuple[str, float]], now: dict[int, tuple[str, float]], s: float) -> dict[str, float]:
    """Percent of one core per name from one `ps` to the next, `s` seconds later."""
    out: dict[str, float] = {}
    for pid, (name, total) in now.items():
        spent = total - before[pid][1] if before.get(pid, ("",))[0] == name else min(total, s)  # a new process: all of its time
        if spent > 0:
            out[name] = out.get(name, 0.0) + 100 * spent / s
    return out


def busy_threads(text: str) -> int | None:
    """How many threads of `ps -M -p PID` are at work; None when it gave no thread."""
    found = [float(m[1].replace(",", ".")) for m in map(THREAD.match, text.splitlines()) if m]
    return sum(cpu >= BUSY for cpu in found) if found else None


def samples(log: str) -> list[dict]:
    """The CPU lines: when each ended (s of the day), its length, the app's busy threads and the percent per name."""
    return [{"end": int(m[1]) * 3600 + int(m[2]) * 60 + float(m[3]), "s": float(m[4]), "threads": None if m[5] == "none" else int(m[5]),
             "cpu": {k: float(v) for k, v in (p.rsplit("=", 1) for p in m[6].split())}} for m in LINE.finditer(log)]


def top(found: list[dict], leave: tuple[str, ...] = ()) -> list[tuple[str, float, float]]:
    """The busiest names with their mean and highest percent; a name missing from a sample counts as 0 there."""
    names = {n for one in found for n in one["cpu"]} - set(leave)
    mean = {n: sum(one["cpu"].get(n, 0.0) for one in found) / len(found) for n in names}
    return [(n, mean[n], max(one["cpu"].get(n, 0.0) for one in found)) for n in sorted(names, key=lambda n: (-mean[n], n))[:SHOWN]]


def summary(log: str) -> str:
    found = samples(log)
    if not found:
        return "STORM-NOT-MEASURED cpu: no sample was taken"
    return (f"STORM-CPU samples={len(found)} cores={os.cpu_count()} percent-of-one-core "
            + " ".join(f"{n}={mean:.0f}/{most:.0f}" for n, mean, most in top(found)))


def reads(stages: str) -> list[dict]:
    """When her engine read, by the app's stage log: each read's kind, turn, begin and end (s of the day)."""
    begun = [at for raw in stages.splitlines() if re.search(r"STAGE turn t=0\.000\b", raw) and (at := storm_stages.second(raw)) is not None]
    out = []
    for n, (at, turn) in enumerate(zip(begun, storm_stages.turns(stages)), 1):
        names = [s for s, _, _ in turn["marks"]]
        if "mind-request" not in names:
            continue
        marks = turn["marks"][names.index("mind-request"):]  # an engine-in before it is another call's
        start = next((i for i, (s, _, _) in enumerate(marks) if s == "engine-in"), len(marks))
        first = next(((i, float(t)) for i, (s, t, _) in enumerate(marks) if i > start and s == "first-token" and t != "?"), None)
        if first is None or marks[start][1] == "?":
            continue
        told = next((d for s, _, d in marks[first[0]:] if s == "prompt-read"), "")
        size = re.search(r"\bread=(\d+)", told)
        out.append({"kind": "cold" if size and int(size[1]) >= COLD_TOKENS else "warm", "turn": n, "from": at + float(marks[start][1]),
                    "to": at + first[1]})
    ahead = None
    for raw in stages.splitlines():
        if re.search(r"STAGE prime-in\b", raw):
            ahead = storm_stages.second(raw)
        elif re.search(r"STAGE prime-read\b", raw) and ahead is not None:
            out.append({"kind": "ahead", "turn": 0, "from": ahead, "to": storm_stages.second(raw)})
            ahead = None
    return sorted(out, key=lambda r: r["from"])


def reading(log: str, stages: str) -> list[str]:
    """What the Mac's cores did while her engine read."""
    found, mine = samples(log), reads(stages)
    if not found or not mine:
        return ["STORM-NOT-MEASURED reading: " + ("no sample was taken" if not found else "the stage log has no read of hers")]
    given = re.findall(r"STAGE (?:ahead-load|engine-load) [^\n]*\bthreads=(\d+)", stages)

    def line(what: str, spans: list[dict]) -> str:
        # A sample is hers when most of it lies inside one read.
        inside = [one for one in found if any(min(r["to"], one["end"]) - max(r["from"], one["end"] - one["s"]) > one["s"] / 2 for r in spans)]
        head = f"STORM-READING {what} s={sum(r['to'] - r['from'] for r in spans):.1f} looks={len(inside)} cores={os.cpu_count()} engine-threads={given[-1] if given else 'not-marked'}"
        if not inside:
            return head
        app = [one["cpu"].get(APP, 0.0) for one in inside]
        threads_ = [one["threads"] for one in inside if one["threads"] is not None]
        others = ",".join(f"{n}:{mean:.0f}" for n, mean, _ in top(inside, (APP,)) if mean >= 1)
        return (head + f" app={sum(app) / len(app):.0f}/{max(app):.0f} app-busy-threads="
                + (f"{sum(threads_) / len(threads_):.1f}/{max(threads_)}" if threads_ else "not-measured") + f' others="{others}"')

    def clock(s: float) -> str:
        return f"{int(s) // 3600:02}:{int(s) // 60 % 60:02}:{int(s) % 60:02}"

    # Only the reads this log saw: the stage log has the whole job's.
    seen = [r for r in mine if r["to"] > found[0]["end"] - found[0]["s"] and r["from"] < found[-1]["end"]]
    out = [line(f"{r['kind']}{' turn=%d' % r['turn'] if r['turn'] else ''} at={clock(r['from'])}", [r]) for r in seen if r["kind"] != "warm"]
    warm = [r for r in seen if r["kind"] == "warm"]
    return out + ([line(f"warm turns={len(warm)}", warm)] if warm else []) or ["STORM-NOT-MEASURED reading: none of her reads fell inside the samples"]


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
    began = time.monotonic()
    try:
        ps = subprocess.run(["ps", "-Ao", "pid=,comm="], capture_output=True, text=True, errors="replace")
        pid = app_pid(ps.stdout)
        if pid is None:
            return "STORM-NOT-MEASURED threads: the app is not running"
        at = time.strftime("%H:%M:%S")
        others: dict[str, float] = {}
        with tempfile.TemporaryDirectory() as folder:
            out = Path(folder) / "sample.txt"
            subprocess.run(["nice", "-n", "10", "sample", str(pid), "1", "50", "-file", str(out)],
                           capture_output=True, timeout=LOOK_LIMIT_S)
            found = threads(out.read_text(errors="replace"), others) if out.exists() else None
    except (OSError, subprocess.SubprocessError) as error:
        return f"STORM-NOT-MEASURED threads: {type(error).__name__} after {time.monotonic() - began:.0f} s"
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
    ap.add_argument("--looks", type=int, default=LOOKS)
    ap.add_argument("--stages", type=Path)
    a = ap.parse_args(argv)
    if a.stages is not None:
        texts = [p.read_text(errors="replace") if p.exists() else "" for p in (a.log, a.stages)]
        print("\n".join(reading(*texts)))
        return 0
    if a.watch is None:
        log = a.log.read_text(errors="replace") if a.log.exists() else ""
        print(summary(log))
        for line in log.splitlines():
            if line.startswith(("STORM-THREADS", "STORM-NOT-MEASURED threads")):
                print(line)
        print(writing(log) or "STORM-NOT-MEASURED threads: no look caught her mind at work")
        return 0
    looked, due = 0, 0.0
    done: list[str] = []
    look: threading.Thread | None = None
    before: dict[int, tuple[str, float]] = {}
    then = 0.0
    with a.log.open("w") as out:
        while alive(a.watch):
            text = subprocess.run(["ps", "-Ao", "pid=,time=,comm="], capture_output=True, text=True, errors="replace").stdout
            at, now = time.time(), time.monotonic()
            all_ = times(text)
            cpu = used(before, all_, now - then) if before else {}
            if before:
                pid = app_pid(re.sub(r"(?m)^(\s*\d+)\s+\S+", r"\1", text))
                rows = subprocess.run(["ps", "-M", "-p", str(pid)], capture_output=True, text=True, errors="replace").stdout if pid else ""
                busy = busy_threads(rows)
                out.write(f"CPU at={time.strftime('%H:%M:%S', time.localtime(at))}.{int(at * 10) % 10} s={now - then:.2f} threads={'none' if busy is None else busy} "
                          + " ".join(f"{n}={v:.0f}" for n, v in sorted(cpu.items(), key=lambda x: -x[1]) if v >= 1) + "\n")
            before, then = all_, now
            while done:
                out.write(done.pop(0) + "\n")
            out.flush()
            if cpu.get(APP, 0) >= LOOK_WHEN and looked < a.looks and now >= due and (look is None or not look.is_alive()):
                looked, due = looked + 1, now + LOOK_EVERY_S
                look = threading.Thread(target=lambda: done.append(stacks()), daemon=True)  # `ps` goes on meanwhile
                look.start()
            time.sleep(EVERY_S)
    return 0


if __name__ == "__main__":
    sys.exit(main())
