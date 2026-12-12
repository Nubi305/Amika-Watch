#!/usr/bin/env python3
"""Fails on a UI test that opens a link with XCUIApplication.open outside AppLinks.swift (ways-in round 54c).

XCUIApplication.open(URL) starts a new app process with the same launch arguments: Compile 49037406572 printed a new
pid at every link it opened, with no crash report. A test that opens a link over a state it built (a sheet up, the
keyboard up, text typed) then measures a fresh app, not that state; rounds 51 and 54 of ways-in read "Done takes the
sheet" from exactly that. Links go through AmikaPhoneUITests/AppLinks.swift: `AppLinks.open` (through the system, the
app left running, with `AppLinks.sameProcess` after it) or, for a test that means to start the app by a link,
`AppLinks.openStartingANewProcess` (with `AppLinks.newProcess`).

Read: a call `<instance>.open(` whose receiver is a value, not a type (it starts with a lower-case letter, as `app`,
`self.app`, `application`) or `XCUIApplication()`, outside comments and strings; `system.open(` (XCUIDevice's, which
keeps the process) is allowed. Type-named helpers (`SettingsNav.open`, `Tabs.open`, `AppLinks.open`) are not links.

    python3 .github/scripts/lint_ui_links.py [files or folders...]   (default: AmikaPhoneUITests, AmikaWatchUITests)
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT = ("AmikaPhoneUITests", "AmikaWatchUITests")
SUPPORT = "AppLinks.swift"
STRING = re.compile(r'"(?:\\.|[^"\\])*"')
CALL = re.compile(r"(XCUIApplication\s*\(\s*\)|\b[a-z_][A-Za-z0-9_]*(?:\s*\.\s*[A-Za-z_][A-Za-z0-9_]*)*)\s*\.\s*open\s*\(")


def code_only(line: str) -> str:
    """The line without its strings and its // comment."""
    line = STRING.sub('""', line)
    return line.split("//", 1)[0]


def problems(path: Path, text: str) -> list[str]:
    if path.name == SUPPORT:
        return []
    found = []
    in_block = False
    for number, raw in enumerate(text.splitlines(), 1):
        line = raw
        if in_block:
            if "*/" not in line:
                continue
            line, in_block = line.split("*/", 1)[1], False
        if "/*" in line and "*/" not in line.split("/*", 1)[1]:
            line, in_block = line.split("/*", 1)[0], True
        for match in CALL.finditer(code_only(line)):
            receiver = re.sub(r"\s+", "", match.group(1))
            if receiver.split(".")[-1] == "system":
                continue
            found.append(f"{path}:{number}: {receiver}.open( starts a new app process; use AppLinks.open "
                         f"(or AppLinks.openStartingANewProcess for a test that means it)")
    return found


def files(args: list[str]) -> list[Path]:
    out: list[Path] = []
    for arg in args or [str(ROOT / d) for d in DEFAULT]:
        path = Path(arg)
        if path.is_dir():
            out += sorted(path.rglob("*.swift"))
        elif path.suffix == ".swift" and path.is_file():
            out.append(path)
    return out


def main(argv: list[str] | None = None) -> int:
    found = []
    for path in files(sys.argv[1:] if argv is None else argv):
        found += problems(path, path.read_text(encoding="utf-8"))
    for line in found:
        print(line)
    if found:
        print(f"lint_ui_links: {len(found)} link(s) opened with XCUIApplication.open outside {SUPPORT}")
        return 1
    print("lint_ui_links: ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
