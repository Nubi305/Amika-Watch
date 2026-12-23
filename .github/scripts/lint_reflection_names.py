#!/usr/bin/env python3
"""Fails on a name or value built by reflection in AmikaCore's sources: `String(describing: self)`, `"\\(self)"` and
`Mirror(reflecting:`.

Reflection walks the type's metadata and allocates on every call. In code that runs per frame it costs more than the
work around it: MotionBone.vrmName was `String(describing: self)`, and MotionBone.mirror searched every bone by that
name, for each bone of each mirrored pose, every frame. The motion acceptance tests simulate minutes of frames on five
seeds, synchronously; on GitHub's 3-core macOS runner they held the test pool's threads long enough that no test
finished for 150 s, and the watchdog stopped the run (Compiles 50966845757 and 50956552280: each stack sample shows a
pool thread in MotionSpecTests, under MotionPose.mirrored -> MotionBone.mirror -> vrmName -> String(describing:)).
On the phone the same code runs 30-60 times a second. A name is a stored string or a table built once (a `static let`).

A use that runs once (a log line, an error message) is marked on its line or the line above with
`// reflection-lint: once` and a sentence saying why.

    python3 .github/scripts/lint_reflection_names.py [files or folders...]   (default: AmikaCore/Sources)
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT = ("AmikaCore/Sources",)
OPT_OUT = "reflection-lint: once"
SHAPES = (
    (re.compile(r"\bString\s*\(\s*describing:\s*self\s*\)"), "String(describing: self)"),
    (re.compile(r'"[^"\n]*\\\(\s*self\s*\)[^"\n]*"'), '"\\(self)"'),
    (re.compile(r"\bMirror\s*\(\s*reflecting:"), "Mirror(reflecting:)"),
)


def code(line: str) -> str:
    """The line without its `//` comment (a `//` inside a string is rare here and errs towards reading more)."""
    at = line.find("//")
    return line if at < 0 else line[:at]


def problems(path: Path) -> list[str]:
    lines = path.read_text(encoding="utf-8").splitlines()
    out = []
    for number, line in enumerate(lines, 1):
        text = code(line)
        for pattern, shape in SHAPES:
            if pattern.search(text):
                above = lines[number - 2] if number > 1 else ""
                if OPT_OUT in line or OPT_OUT in above:
                    continue
                out.append(f"{path.relative_to(ROOT) if path.is_relative_to(ROOT) else path}:{number}: "
                           f"{shape} builds the name by reflection on every call: use a stored string or a static table")
    return out


def main(argv: list[str] | None = None) -> int:
    args = sys.argv[1:] if argv is None else argv
    roots = [Path(a) if Path(a).is_absolute() else ROOT / a for a in (args or DEFAULT)]
    found = []
    for root in roots:
        files = [root] if root.is_file() else sorted(root.rglob("*.swift"))
        for path in files:
            found.extend(problems(path))
    for line in found:
        print(line)
    print(f"lint_reflection_names: {len(found)} problem(s)")
    return 1 if found else 0


if __name__ == "__main__":
    raise SystemExit(main())
