#!/usr/bin/env python3
"""Fails on a UI test that opens a link any way but AppLinks (ways-in rounds 54c and 57).

XCUIApplication.open(URL) starts a new app process with the same launch arguments: Compile 49037406572 printed a new
pid at every link it opened, with no crash report. A test that opens a link over a state it built (a sheet up, the
keyboard up, text typed) then measures a fresh app, not that state; rounds 51 and 54 of ways-in read "Done takes the
sheet" from exactly that. Links go through AmikaPhoneUITests/AppLinks.swift: `AppLinks.open` (through the system, the
app left running) or, for a test that means to start the app by a link, `AppLinks.openStartingANewProcess`.

An allow-list, not a shape (reviewer round 57-1: 19 of 27 shapes of a real XCUIApplication.open passed the first
version). Comments are blanked first (strings are kept: an `.open` inside an interpolation is code); then:

  1. Every member named `open` (`.open`, with any spacing, line breaks or backticks, called or not) fails unless its
     receiver is AppLinks, XCUIDevice.shared.system, SettingsNav or Tabs (the screen helpers, which open no link).
  2. A bare `open(` or `open` reference inside an `extension XCUIApplication` (or of a typealias of it) fails.
  3. Every `AppLinks.open(` must be followed, in the same function, by `AppLinks.sameProcess(`, and every
     `AppLinks.openStartingANewProcess(` by `AppLinks.newProcess(` (reviewer round 57-5): a link with no process
     check could measure a fresh app again unseen.

AppLinks.swift itself is not read.

    python3 .github/scripts/lint_ui_links.py [files or folders...]   (default: AmikaPhoneUITests, AmikaWatchUITests)
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT = ("AmikaPhoneUITests", "AmikaWatchUITests")
SUPPORT = "AppLinks.swift"
ALLOWED = ("AppLinks", "XCUIDevice.shared.system", "SettingsNav", "Tabs")
MEMBER = re.compile(r"\.\s*`?open`?(?![\w`])")
BARE = re.compile(r"(?<![\w.`$])`?open`?(?![\w`])")
FUNC = re.compile(r"\bfunc\b")


def blank_comments(text: str) -> str:
    """The text with // and /* */ comments replaced by spaces (line breaks kept); strings kept as they are."""
    out = []
    i, n = 0, len(text)
    in_string = in_block = in_line = False
    while i < n:
        c = text[i]
        if in_line:
            if c == "\n":
                in_line = False
                out.append(c)
            else:
                out.append(" ")
        elif in_block:
            if text.startswith("*/", i):
                in_block = False
                out.append("  ")
                i += 2
                continue
            out.append("\n" if c == "\n" else " ")
        elif in_string:
            if c == "\\" and i + 1 < n:
                out.append(text[i:i + 2])
                i += 2
                continue
            if c == '"':
                in_string = False
            out.append(c)
        elif text.startswith("//", i):
            in_line = True
            out.append("  ")
            i += 2
            continue
        elif text.startswith("/*", i):
            in_block = True
            out.append("  ")
            i += 2
            continue
        else:
            if c == '"':
                in_string = True
            out.append(c)
        i += 1
    return "".join(out)


def receiver_allowed(before: str) -> bool:
    """The name right before `.open` (spacing around its dots removed) is exactly an allowed receiver."""
    tight = re.sub(r"\s*\.\s*", ".", before.rstrip())
    match = re.search(r"[\w.$`]+$", tight)
    return bool(match) and match.group(0) in ALLOWED


def extension_spans(code: str) -> list[tuple[int, int]]:
    """Where `extension XCUIApplication` (or of a typealias of it) bodies are."""
    names = {"XCUIApplication"} | set(re.findall(r"\btypealias\s+(\w+)\s*=\s*XCUIApplication\b", code))
    spans = []
    for match in re.finditer(r"\bextension\s+(\w+)\b[^{]*\{", code):
        if match.group(1) not in names:
            continue
        depth, i = 1, match.end()
        while i < len(code) and depth:
            depth += {"{": 1, "}": -1}.get(code[i], 0)
            i += 1
        spans.append((match.end(), i))
    return spans


def line_of(code: str, index: int) -> int:
    return code.count("\n", 0, index) + 1


def function_end(code: str, index: int) -> int:
    """Where the function holding `index` ends: the next `func` after it, or the file's end."""
    match = FUNC.search(code, index)
    return match.start() if match else len(code)


def problems(path: Path, text: str) -> list[str]:
    if path.name == SUPPORT:
        return []
    code = blank_comments(text)
    found = []
    for match in MEMBER.finditer(code):
        if not receiver_allowed(code[:match.start()]):
            found.append(f"{path}:{line_of(code, match.start())}: .open on something other than AppLinks starts a "
                         f"new app process; use AppLinks.open (or AppLinks.openStartingANewProcess for a test that "
                         f"means it)")
    for start, end in extension_spans(code):
        for match in BARE.finditer(code, start, end):
            if re.search(r"\bfunc\s*$", code[:match.start()]):
                continue
            found.append(f"{path}:{line_of(code, match.start())}: open inside an XCUIApplication extension; use "
                         f"AppLinks")
    for call, check in (("AppLinks.open(", "AppLinks.sameProcess("),
                        ("AppLinks.openStartingANewProcess(", "AppLinks.newProcess(")):
        for match in re.finditer(re.escape(call), code):
            if check not in code[match.end():function_end(code, match.end())]:
                found.append(f"{path}:{line_of(code, match.start())}: {call} with no {check} after it in the same "
                             f"function")
    return sorted(set(found), key=lambda line: int(line.split(":")[1]))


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
        print(f"lint_ui_links: {len(found)} problem(s): a link opened outside AppLinks, or with no process check")
        return 1
    print("lint_ui_links: ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
