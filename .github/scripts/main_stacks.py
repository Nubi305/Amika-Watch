#!/usr/bin/env python3
"""Print the main thread's heavy path from macOS `sample` files (crash-hunt: the release probe's main-thread gaps).

The release probe's 100 ms heartbeat (ReleaseProbe.mainGap) says how long the app's main thread went without a beat,
not what it was doing. compile.yml's release-probe job samples the app every 20 s while the probe runs
(`sample <pid> 2`); this prints, per file, the main thread's frames that were on its stack in at least `--share` of
the samples, so a long gap names the code that held the main thread. A path ending in mach_msg under CFRunLoop is a
main thread that was idle. Any other thread of the app whose heavy path runs the app's code and does not end in a
wait is printed too (a turn that hangs with main free: a loop that never ends). So is a thread caught handing a block to
the main queue (`handing to main`): one parked there leaves main asleep with its queue full. Prints only frames and counts, never
what anyone typed.

    python3 .github/scripts/main_stacks.py build/samples/*.txt
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

THREAD = re.compile(r"^\s{4}(\d+)\s+Thread_\S+")
FRAME = re.compile(r"^([\s+!:|]*)(\d+)\s+(.*)$")


WAITS = re.compile(r"__psynch_cvwait|semaphore_wait|mach_msg|__workq_kernreturn|kevent|__ulock_wait|__semwait|"
                   r"_pthread_wqthread|start_wqthread|__select|nanosleep")


def heavy(lines: list[str], start: int, share: float, width: int, limit: int) -> tuple[int, list[str], str]:
    """One thread's frames seen in at least `share` of its samples: (samples, indented frames, its deepest frame)."""
    total = int(THREAD.match(lines[start]).group(1))
    out, leaf = [], ""
    for line in lines[start + 1:]:
        if THREAD.match(line) or not line.strip() or line.startswith("Total number in stack"):
            break
        m = FRAME.match(line)
        if not m or int(m.group(2)) < share * total:
            continue
        leaf = m.group(3)
        if len(out) < limit:
            depth = len(m.group(1)) // 2
            out.append((f"{' ' * min(depth, 40)}{m.group(2)} {m.group(3)}")[:width])
    return total, out, leaf


TAKEN = re.compile(r"^Date/Time:\s+\S+ (\S+)", re.M)


def taken(text: str) -> str:
    """When the sample was really taken (its own header): a starved runner attaches seconds after the file is named."""
    m = TAKEN.search(text)
    return m.group(1) if m else "unknown"


# libdispatch on the way to the main queue: the push, then the message that wakes the main run loop.
HANDING = re.compile(r"_dispatch_main_queue_(?:push|wakeup)|_dispatch_runloop_queue_(?:poke|wakeup)|"
                     r"_dispatch_send_wakeup_runloop_thread")


def handing(lines: list[str], start: int, width: int) -> list[str]:
    """The frames down to where this thread was handing work to the main queue, whatever its share; [] if it was not."""
    path: list[tuple[int, str]] = []
    for line in lines[start + 1:]:
        if THREAD.match(line) or not line.strip() or line.startswith("Total number in stack"):
            break
        m = FRAME.match(line)
        if not m:
            continue
        depth = len(m.group(1)) // 2
        path = [p for p in path if p[0] < depth] + [(depth, f"{m.group(2)} {m.group(3)}")]
        if HANDING.search(m.group(3)):
            return [(" " * min(d, 40) + f)[:width] for d, f in path]
    return []


def main_path(text: str, share: float = 0.3, width: int = 200, limit: int = 60) -> list[str]:
    """The main thread's frames seen in at least `share` of its samples, indented by depth; then any other thread
    whose heavy path runs the app's code (`(in Amika)`) and ends in no wait: a thread that was busy, not parked."""
    lines = text.splitlines()
    starts = [i for i, l in enumerate(lines) if THREAD.match(l)]
    main = next((i for i in starts if "com.apple.main-thread" in lines[i]), None)
    if main is None:
        return []
    total, frames, _ = heavy(lines, main, share, width, limit)
    out = [f"main thread: {total} samples"] + frames
    for i in starts:
        if i == main:
            continue
        total, frames, leaf = heavy(lines, i, share, width, limit)
        if any("(in Amika)" in f for f in frames) and leaf and not WAITS.search(leaf):
            name = re.sub(r"^\s*\d+\s+", "", lines[i]).strip()[:120]
            out += [f"busy thread {name}: {total} samples"] + frames
    for i in starts:
        if i != main and (path := handing(lines, i, width)):
            out += [f"handing to main {re.sub(r'^\s*\d+\s+', '', lines[i]).strip()[:120]}"] + path
    return out


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("files", nargs="*")
    ap.add_argument("--share", type=float, default=0.3)
    args = ap.parse_args(argv)
    for f in sorted(args.files):
        text = Path(f).read_text(errors="replace")
        path = main_path(text, args.share)
        print(f"MAIN-STACK {Path(f).stem} taken={taken(text)}")
        for line in path or ["no main thread in this sample"]:
            print(f"MAIN-STACK   {line}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
