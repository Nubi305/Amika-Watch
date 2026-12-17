#!/usr/bin/env python3
"""Counts an xcodebuild log's warnings (ship-27: the warning count on each Xcode leg), once each.

    python3 .github/scripts/xcode_warnings.py <label> <log> [<log> ...] [--list N]

xcodebuild prints one warning many times (per architecture, per target that compiles the file, again in a summary), so
a warning is counted once per "file:line: warning: text". Prints, for ci_summary-style reading:

    WARNINGS <label> total=N deprecated=N swift6=N other=N
    WARNING <file>:<line>: <text>          (the first N, deprecations first; --list 0 prints none)

Never fails: a count is evidence, not a gate. Standard library only.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

# "/path/File.swift:12:5: warning: 'x' was deprecated in iOS 27.0" (the column is optional; a warning with no file,
# such as a linker's, is kept under its text alone).
LINE = re.compile(r"^(?:(?P<file>/[^:\n]+):(?P<line>\d+)(?::\d+)?: )?warning: (?P<text>.+?)\s*$")
DEPRECATED = re.compile(r"deprecated|obsoleted|unavailable in", re.I)
SWIFT6 = re.compile(r"Sendable|isolat|actor|concurren|data race|nonisolated|Swift 6 language mode", re.I)


def unique(lines) -> dict[str, str]:
    """key -> printed form, in first-seen order."""
    found: dict[str, str] = {}
    for raw in lines:
        match = LINE.match(raw.strip())
        if not match:
            continue
        where = f"{Path(match['file']).name}:{match['line']}" if match["file"] else "(no file)"
        key = f"{match['file'] or ''}:{match['line'] or ''}:{match['text']}"
        found.setdefault(key, f"{where}: {match['text']}")
    return found


def kind(text: str) -> str:
    if DEPRECATED.search(text):
        return "deprecated"
    if SWIFT6.search(text):
        return "swift6"
    return "other"


def report(label: str, paths: list[str], limit: int = 40) -> list[str]:
    lines: list[str] = []
    for path in paths:
        try:
            lines += Path(path).read_text(encoding="utf-8", errors="replace").splitlines()
        except OSError:
            continue
    found = list(unique(lines).values())
    counts = {"deprecated": 0, "swift6": 0, "other": 0}
    for text in found:
        counts[kind(text)] += 1
    out = [f"WARNINGS {label} total={len(found)} deprecated={counts['deprecated']} swift6={counts['swift6']} "
           f"other={counts['other']}"]
    order = {"deprecated": 0, "swift6": 1, "other": 2}
    out += [f"WARNING {text}" for text in sorted(found, key=lambda t: order[kind(t)])[:limit]]
    return out


def main(argv: list[str]) -> int:
    limit = 40
    if "--list" in argv:
        i = argv.index("--list")
        limit = int(argv[i + 1])
        argv = argv[:i] + argv[i + 2:]
    if len(argv) < 2:
        print(__doc__.strip().splitlines()[2].strip())
        return 0
    print("\n".join(report(argv[0], argv[1:], limit)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
