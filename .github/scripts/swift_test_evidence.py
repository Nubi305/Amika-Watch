#!/usr/bin/env python3
"""What a failed `swift test` log says, in few lines. check_all.sh calls this when its Swift step fails.

A failing test names itself in the log, and its lines were all check_all printed. A run that dies on a signal
names no test: its last lines are registers and the list of images, and the part that helps is the crashed
thread's frames further up (three sessions lost that evidence on 2026-12-13, F-ci-148). This prints, in order:

  - the failing lines (at most 20), as before;
  - the lines that say the run died (the fatal message, the signal), when there are any;
  - the crashed thread's frames (at most 40 lines) and, for every other thread, its first frame inside this
    package's tests or sources, so the report says what was running;
  - the log's last 40 lines, when no crashed thread was found.

    python3 .github/scripts/swift_test_evidence.py <log>

It reads a log and decides nothing: check_all.sh's own verdict stands.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

FAILING = re.compile(r"failed|recorded an issue|error:")
DIED = re.compile(r"Fatal |unexpected signal code|\*\*\* Signal \d+|Program crashed|Segmentation fault|Illegal instruction")
THREAD = re.compile(r"^Thread \d+")
CRASHED = re.compile(r"^Thread \d+.*\bcrashed\b")
END_OF_THREADS = re.compile(r"^(Registers|Images|Backtrace took)\b")
OURS = re.compile(r"\bAmika\w*|\.swift:\d+")
MAX_FAILING, MAX_DIED, MAX_FRAMES, TAIL = 20, 8, 40, 40


def threads(lines: list[str]) -> list[tuple[str, list[str]]]:
    """Each thread's heading and its frames (blank lines dropped), in the log's order."""
    found: list[tuple[str, list[str]]] = []
    current: list[str] | None = None
    for line in lines:
        if THREAD.match(line):
            current = []
            found.append((line.strip(), current))
        elif END_OF_THREADS.match(line):
            current = None
        elif current is not None and line.strip():
            current.append(line.rstrip())
    return found


def evidence(text: str) -> list[str]:
    lines = text.splitlines()
    out: list[str] = []
    failing = [line for line in lines if FAILING.search(line)][:MAX_FAILING]
    out += failing
    died = [line for line in lines if DIED.search(line) and line not in failing][:MAX_DIED]
    if died:
        out += ["-- the run died:"] + died
    all_threads = threads(lines)
    crashed = [(head, frames) for head, frames in all_threads if CRASHED.match(head)]
    for head, frames in crashed:
        out += [f"-- {head}"] + frames[:MAX_FRAMES]
        if len(frames) > MAX_FRAMES:
            out.append(f"   ({len(frames) - MAX_FRAMES} more frames in the log)")
    if crashed:
        for head, frames in all_threads:
            if CRASHED.match(head):
                continue
            ours = next((frame for frame in frames if OURS.search(frame)), None)
            if ours:
                out.append(f"-- {head} was in: {ours.strip()}")
    else:
        out += [f"-- the log's last {min(TAIL, len(lines))} lines:"] + lines[-TAIL:]
    return out


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__)
        return 2
    try:
        text = Path(argv[1]).read_text(encoding="utf-8", errors="replace")
    except OSError as error:
        print(f"swift_test_evidence: cannot read {argv[1]}: {error}")
        return 0
    print("\n".join(evidence(text)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
