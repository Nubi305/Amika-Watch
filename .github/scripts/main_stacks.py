#!/usr/bin/env python3
"""Print the main thread's heavy path from macOS `sample` files (crash-hunt: the release probe's main-thread gaps).

The release probe's 100 ms heartbeat (ReleaseProbe.mainGap) says how long the app's main thread went without a beat,
not what it was doing. compile.yml's release-probe job samples the app every 20 s while the probe runs
(`sample <pid> 2`); this prints, per file, the main thread's frames that were on its stack in at least `--share` of
the samples, so a long gap names the code that held the main thread. A path ending in mach_msg under CFRunLoop is a
main thread that was idle. Prints only frames and counts, never what anyone typed.

    python3 .github/scripts/main_stacks.py build/samples/*.txt
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

THREAD = re.compile(r"^\s{4}(\d+)\s+Thread_\S+")
FRAME = re.compile(r"^([\s+!:|]*)(\d+)\s+(.*)$")


def main_path(text: str, share: float = 0.3, width: int = 200, limit: int = 60) -> list[str]:
    """The main thread's frames seen in at least `share` of its samples, indented by depth."""
    lines = text.splitlines()
    start = next((i for i, l in enumerate(lines) if THREAD.match(l) and "com.apple.main-thread" in l), None)
    if start is None:
        return []
    total = int(THREAD.match(lines[start]).group(1))
    out = [f"main thread: {total} samples"]
    for line in lines[start + 1:]:
        if THREAD.match(line) or not line.strip() or line.startswith("Total number in stack"):
            break
        m = FRAME.match(line)
        if not m or int(m.group(2)) < share * total:
            continue
        depth = len(m.group(1)) // 2
        out.append((f"{' ' * min(depth, 40)}{m.group(2)} {m.group(3)}")[:width])
        if len(out) > limit:
            break
    return out


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("files", nargs="*")
    ap.add_argument("--share", type=float, default=0.3)
    args = ap.parse_args(argv)
    for f in sorted(args.files):
        path = main_path(Path(f).read_text(errors="replace"), args.share)
        print(f"MAIN-STACK {Path(f).stem}")
        for line in path or ["no main thread in this sample"]:
            print(f"MAIN-STACK   {line}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
