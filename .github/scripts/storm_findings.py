#!/usr/bin/env python3
"""crash-storm (docs/briefs/crash-storm.md, item 1): the sanitizers' and runtime checkers' findings in a test log, one
`STORM-` line each, the same finding printed once however often it was hit.

Read: Thread Sanitizer and Address Sanitizer reports (their SUMMARY line, and the first frame in our code),
Undefined Behaviour Sanitizer's `runtime error:` lines, the Main Thread Checker, Swift's runtime concurrency checks
(an unexpected executor, a wrong actor isolation), and Swift's `Fatal error:` traps.

    python3 storm_findings.py LOG [--job NAME] [--limit N]

Exit 1 when there is a finding, 0 when there is none (it prints STORM-FINDINGS 0 then).
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

KINDS = [
    ("TSAN", re.compile(r"^SUMMARY: ThreadSanitizer: (.+)$")),
    ("ASAN", re.compile(r"^SUMMARY: AddressSanitizer: (.+)$")),
    ("UBSAN", re.compile(r"^(\S+:\d+:\d+): runtime error: (.+)$")),
    ("MAIN-THREAD", re.compile(r"Main Thread Checker: (.+)$")),
    ("ISOLATION", re.compile(r"((?:Incorrect actor executor assumption|unexpected executor|"
                              r"is not (?:on|isolated to) the (?:main actor|expected executor)|"
                              r"dispatch_assert_queue_fail|BUG IN CLIENT OF LIBDISPATCH)[^\n]*)")),
    ("SWIFT-TRAP", re.compile(r"((?:Swift/)?\S*\.swift:\d+: Fatal error: .+|Fatal error: .+)$")),
]
TIMESTAMP = re.compile(r"^\d{4}-\d{2}-\d{2}[ T][\d:.]+\S*\s+")
# Frames of a sanitizer report: "    #3 0x1234 in Module.function file.swift:12" (ours: an Amika name)
FRAME = re.compile(r"^\s*#\d+ 0x[0-9a-f]+ in (.+?)(?: \(.*\))?$")


def findings(lines: list[str]) -> list[tuple[str, str]]:
    seen: dict[tuple[str, str], int] = {}
    ours = ""
    for raw in lines:
        line = TIMESTAMP.sub("", raw.rstrip("\n"))
        frame = FRAME.match(line)
        if frame and not ours and "Amika" in frame.group(1):
            ours = frame.group(1)[:200]
        if line.startswith(("WARNING: ThreadSanitizer", "==", "ERROR: AddressSanitizer")):
            ours = ""
        for kind, pattern in KINDS:
            match = pattern.search(line)
            if not match:
                continue
            text = ": ".join(g for g in match.groups() if g)
            text = re.sub(r"0x[0-9a-f]+", "0x…", text)[:300]
            if kind in ("TSAN", "ASAN") and ours:
                text += f" | first frame of ours: {ours}"
            key = (kind, text)
            seen[key] = seen.get(key, 0) + 1
            break
    return [(kind, f"{text} (x{count})") for (kind, text), count in seen.items()]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("log", type=Path)
    parser.add_argument("--job", default="")
    parser.add_argument("--limit", type=int, default=60)
    args = parser.parse_args(argv)
    try:
        lines = args.log.read_text(errors="replace").splitlines()
    except OSError:
        print(f"STORM-FINDINGS no log{' for ' + args.job if args.job else ''}: the run did not get that far")
        return 1
    found = findings(lines)
    where = f" {args.job}" if args.job else ""
    for kind, text in found[:args.limit]:
        print(f"STORM-{kind}{where} {text}")
    if len(found) > args.limit:
        print(f"STORM-FINDINGS{where} {len(found) - args.limit} more not printed")
    print(f"STORM-FINDINGS{where} {len(found)}")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
