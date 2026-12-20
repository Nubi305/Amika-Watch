#!/usr/bin/env python3
"""Fails on `self?.` used after `guard let self` in the same block.

Xcode 26.3 refuses it ("cannot use optional chaining on non-optional value of type ..."), and app code is not compiled
on Linux, so this mistake reached the macOS run (AmikaWatch/Services/WatchResilience.swift, 2026-12-02). The block is
read from indentation, which is how this repository's Swift is laid out: after a `guard let self` line, every
following line indented at least as far belongs to it, until a line indented less, or a `case`/`default` label at the
guard's own depth or less (a guard inside a switch case unwraps `self` for that case only).

    python3 .github/scripts/lint_unwrapped_self.py [files or folders...]   (default: the app folders)
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT = ("AmikaPhone", "AmikaWatch", "AmikaMac", "Shared", "AmikaWidgets", "AmikaComplication", "AmikaShare", "AmikaCore/Sources")
GUARD = re.compile(r"\bguard\s+let\s+self\b(?!\s*=\s*(?!self\b))|\bif\s+let\s+self\b\s*(?:\{|,|$)")
LABEL = re.compile(r"\s*(?:case\b.*:|default\s*:)\s*(?://.*)?$")
USE = re.compile(r"\bself\?\.")


def depth(line: str) -> int:
    return len(line) - len(line.lstrip(" "))


def code(line: str) -> str:
    return line.split("//", 1)[0]


def problems(text: str) -> list[tuple[int, str]]:
    lines = text.split("\n")
    found: list[tuple[int, str]] = []
    for start, line in enumerate(lines):
        match = GUARD.search(code(line))
        if not match or "guard" not in match.group(0):
            continue  # `if let self {` unwraps inside its braces only; the guard form is the one that leaks down
        d = depth(line)
        for number in range(start + 1, len(lines)):
            below = lines[number]
            if not below.strip():
                continue
            if depth(below) < d or (depth(below) <= d and LABEL.match(below)):
                break
            if USE.search(code(below)):
                found.append((number + 1, below.strip()))
    return found


def main(argv: list[str]) -> int:
    targets = [Path(a) for a in argv] or [ROOT / d for d in DEFAULT]
    files = [f for t in targets for f in ([t] if t.is_file() else sorted(t.rglob("*.swift")) if t.is_dir() else [])]
    bad = 0
    for file in files:
        for number, line in problems(file.read_text(encoding="utf-8")):
            bad += 1
            shown = file.relative_to(ROOT) if file.is_relative_to(ROOT) else file
            print(f"{shown}:{number}: `self?.` after `guard let self` (self is not optional here): {line}")
    if bad:
        return 1
    print(f"`self?.` after `guard let self`: none in {len(files)} files")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
