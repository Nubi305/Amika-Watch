#!/usr/bin/env python3
"""Every `Name.shared` in the Swift files must be a type some file here declares, or an Apple or package one listed below.

Linux parses the app targets but does not compile them, so when one branch deletes a type and another still calls it,
the join looks fine until a Mac run fails (2026-12-22: LipSyncClock, Compile 51122339725). Run: lint_shared_names.py [root]
"""
import re
import subprocess
import sys
from pathlib import Path

OUTSIDE = {"AVAudioApplication", "AlarmManager", "BGTaskScheduler", "ControlCenter", "KSCrash", "MXMetricManager", "NSApplication",
           "NSWorkspace", "UIApplication", "URLCache", "URLSession", "WKApplication", "WidgetCenter", "XCUIDevice"}
DECLARED = re.compile(r"\b(?:class|struct|enum|actor|typealias)\s+([A-Z]\w*)")
USED = re.compile(r"(?<![\w.])([A-Z]\w*)\.shared\b")
STRING = re.compile(r'"(?:\\.|[^"\\])*"')


def problems(files: dict[str, str]) -> list[str]:
    """`files`: path to text. One line for each use of a name nothing declares."""
    declared = {name for text in files.values() for name in DECLARED.findall(text)} | OUTSIDE
    out = []
    for path, text in sorted(files.items()):
        for number, line in enumerate(text.splitlines(), 1):
            code = STRING.sub('""', line).split("//")[0]
            out += [f"{path}:{number}: {name}.shared: no Swift file here declares {name}"
                    for name in USED.findall(code) if name not in declared]
    return out


def main() -> int:
    root = Path(sys.argv[1] if len(sys.argv) > 1 else ".")
    names = subprocess.run(["git", "ls-files", "*.swift"], cwd=root, check=True, capture_output=True, text=True).stdout.split("\n")
    files = {n: (root / n).read_text(encoding="utf-8") for n in names if n and (root / n).exists()}
    found = problems(files)
    print("\n".join(found) if found else f"shared names: {len(files)} Swift files, every one declared")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
