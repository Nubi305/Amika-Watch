#!/usr/bin/env python3
"""App code that uses an AmikaCore type or static member that is not public.

The apps import AmikaCore as a module, so only `public` (or `open`) names are visible to them. Linux builds AmikaCore
and its tests (which use `@testable import`, seeing internal names too) but never the apps, so a missing `public`
first shows on the macOS run: "'rolePlayTurns' is inaccessible due to 'internal' protection level"
(AmikaPhone/Services/PhoneBrain.swift, CI run 47005188688, 2026-12-03).

What is read, by layout (this repository's Swift: 4-space indents, `}` closing a top-level block at column 0):
- AmikaCore's top-level types and extensions, and the members declared directly inside them (one indent level):
  public when marked public/open, or when declared in a `public extension`, or a `case` of a public enum.
- In app code, `Type.member` where Type is an AmikaCore type: flagged when `member` is declared in AmikaCore for that
  type and never publicly. A bare mention of an AmikaCore type that is not public is flagged too.
- In app code, `Type(` where Type is an AmikaCore struct, class or actor with no public `init`: its implicit
  memberwise (or no-argument) initializer is internal, so the app cannot build one: "'PocketTurnStart' initializer
  is inaccessible due to 'internal' protection level" (AmikaPhone/Services/PhonePocket.swift, CI run 47510274805).
Not seen: instance members (`value.member`), which need types; members of nested types.

    python3 .github/scripts/lint_core_access.py
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CORE = ROOT / "AmikaCore" / "Sources" / "AmikaCore"
APP_DIRS = ("AmikaPhone", "AmikaWatch", "AmikaMac", "Shared", "AmikaWidgets", "AmikaComplication", "AmikaShare")

TOP = re.compile(r"^(?P<mods>(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|open|internal|fileprivate|private|final|indirect)\s+)*)"
                 r"(?P<kind>enum|struct|class|actor|protocol|extension)\s+(?P<name>[A-Z]\w*)")
MEMBER = re.compile(r"^    (?P<mods>(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|open|internal|fileprivate|private|static|class|final|"
                    r"nonisolated|mutating|override|lazy|weak|unowned|indirect|convenience|required)\s+)*)"
                    r"(?P<kind>let|var|func|case|enum|struct|class|typealias)\s+(?P<name>[A-Za-z_]\w*)")
INIT = re.compile(r"^    (?P<mods>(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|open|internal|fileprivate|private|nonisolated|"
                  r"override|convenience|required)\s+)*)init[?!]?\s*[(<]")
BUILT = ("struct", "class", "actor")  # kinds whose implicit initializer is internal even when the type is public


def strip(line: str) -> str:
    return line.split("//", 1)[0]


def read_core() -> tuple[dict[str, bool], dict[str, dict[str, bool]]]:
    """(type -> is public, type -> {member -> declared public anywhere})."""
    types, members, _ = read_core_inits()
    return types, members


def read_core_inits() -> tuple[dict[str, bool], dict[str, dict[str, bool]], dict[str, bool]]:
    """read_core's two tables, and struct/class/actor type -> has a public init (declared in it or an extension)."""
    types: dict[str, bool] = {}
    members: dict[str, dict[str, bool]] = {}
    inits: dict[str, bool] = {}
    for path in sorted(CORE.rglob("*.swift")):
        current = None
        default_public = False
        enum_public = False
        for line in path.read_text(encoding="utf-8").split("\n"):
            if line.startswith("}"):
                current = None
                continue
            top = TOP.match(line)
            if top and not line.startswith(" "):
                current = top.group("name")
                public = bool(re.search(r"\b(public|open)\b", top.group("mods")))
                if top.group("kind") != "extension":
                    types[current] = types.get(current, False) or public
                if top.group("kind") in BUILT:
                    inits.setdefault(current, False)
                default_public = top.group("kind") == "extension" and public
                enum_public = top.group("kind") == "enum" and public
                continue
            if current is None:
                continue
            i = INIT.match(strip(line))
            if i:
                explicit = re.search(r"\b(public|open|internal|fileprivate|private)\b", i.group("mods"))
                if re.search(r"\b(public|open)\b", i.group("mods")) or (not explicit and default_public):
                    inits[current] = True
                elif current not in inits:
                    inits[current] = False  # an extension's init, seen before its type's own file
                continue
            m = MEMBER.match(strip(line))
            if not m:
                continue
            mods, kind, name = m.group("mods"), m.group("kind"), m.group("name")
            explicit = re.search(r"\b(public|open|internal|fileprivate|private)\b", mods)
            public = bool(re.search(r"\b(public|open)\b", mods)) or (not explicit and default_public) or \
                (kind == "case" and enum_public)
            table = members.setdefault(current, {})
            table[name] = table.get(name, False) or public
    built = {name for name in inits if name in types}  # declared as a struct/class/actor somewhere, not only extended
    return types, members, {name: inits[name] for name in built}


def problems() -> list[str]:
    types, members, inits = read_core_inits()
    app_declared: set[str] = set()
    files = [p for d in APP_DIRS if (ROOT / d).is_dir() for p in sorted((ROOT / d).rglob("*.swift"))]
    for path in files:
        for line in path.read_text(encoding="utf-8").split("\n"):
            top = TOP.match(line)
            if top and top.group("kind") != "extension":
                app_declared.add(top.group("name"))
    use = re.compile(r"\b(" + "|".join(sorted(map(re.escape, types), key=len, reverse=True)) + r")\b(?:\.([a-z_]\w*))?(\()?") if types else None
    found = []
    for path in files:
        for number, line in enumerate(path.read_text(encoding="utf-8").split("\n"), 1):
            code = re.sub(r'"(?:[^"\\]|\\.)*"', '""', strip(line))
            for m in use.finditer(code) if use else ():
                name, member = m.group(1), m.group(2)
                if name in app_declared:
                    continue
                where = f"{path.relative_to(ROOT)}:{number}"
                if not types.get(name, True):
                    found.append(f"{where}: AmikaCore's {name} is not public")
                elif member and member in members.get(name, {}) and not members[name][member]:
                    found.append(f"{where}: {name}.{member} is not public in AmikaCore")
                elif not member and m.group(3) and m.start() > 0 and code[m.start() - 1] == "." :
                    continue  # `Other.Name(`: a nested or another module's type of the same name
                elif not member and m.group(3) and inits.get(name) is False:
                    found.append(f"{where}: AmikaCore's {name} has no public init (its implicit one is internal)")
    return sorted(set(found))


def main() -> int:
    found = problems()
    for line in found:
        print(line)
    if found:
        return 1
    print("App code uses only public AmikaCore names (types and Type.member)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
