#!/usr/bin/env python3
"""A UI test may call only helpers its own target has: `StormChat.buttons(...)` needs a StormChat with a `buttons` in the
same UI-test folder.

Linux parses the UI tests and never compiles them, so a call to a helper that only another branch had cost release
candidate 3 its Compile (2026-12-23: `type 'StormChat' has no member 'buttons'`, inside a string's interpolation). For each
UI-test folder of project.yml (one folder is one target):
  - `Name.member`, where the folder declares Name with no superclass that could bring the member: Name declares it there;
  - a `Storm...` type, and any type only another UI-test folder declares: this folder declares it.
Not seen: what an instance is asked for (`chat.buttons`), a free function, wrong arguments. Run: lint_ui_helpers.py [root]
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from check_guards import lex_swift  # noqa: E402

FOLDERS = ("AmikaPhoneUITests", "AmikaWatchUITests", "AmikaMacUITests")
TYPE = re.compile(r"\b(class|struct|enum|actor|protocol|extension)\s+([A-Z]\w*)([^{;}]*)\{")
ALIAS = re.compile(r"\btypealias\s+([A-Z]\w*)")
MEMBER = re.compile(r"\b(?:func|var|let|typealias|class|struct|enum|actor)\s+`?(\w+)")
CASES = re.compile(r"\bcase\s+([a-z]\w*(?:\([^)]*\))?(?:\s*=\s*[^,\n]+)?(?:\s*,\s*[a-z]\w*(?:\([^)]*\))?(?:\s*=\s*[^,\n]+)?)*)")
USED = re.compile(r"(?<![\w.])([A-Z]\w*)(?:\s*\.\s*(`?\w+`?)|(?=\())")
BUILT_IN = {"self", "Type", "init", "allCases"}


def body(code: str, start: int) -> str:
    depth = 1
    for i in range(start, len(code)):
        depth += {"{": 1, "}": -1}.get(code[i], 0)
        if not depth:
            return code[start:i]
    return code[start:]


def declared(codes: list[str]) -> tuple[dict[str, set[str]], set[str]]:
    """Every type the folder declares with its members (its extensions' too), and those whose members are not all here:
    a class with something after its colon, a typealias."""
    members: dict[str, set[str]] = {}
    extended: dict[str, set[str]] = {}
    open_ended: set[str] = set()
    for code in codes:
        for m in TYPE.finditer(code):
            inside = body(code, m.end())
            found = set(MEMBER.findall(inside))
            for names in CASES.findall(inside):
                found |= set(re.findall(r"(?:^|,)\s*([a-z]\w*)", re.sub(r"\([^)]*\)", "", names)))
            (extended if m[1] == "extension" else members).setdefault(m[2], set()).update(found)
            if m[1] in ("class", "protocol") and ":" in m[3]:
                open_ended.add(m[2])
        for name in ALIAS.findall(code):
            members.setdefault(name, set())
            open_ended.add(name)
    for name, more in extended.items():
        if name in members:
            members[name] |= more
    return members, open_ended


def problems(folders: dict[str, dict[str, str]]) -> list[str]:
    """`folders`: folder to its files, path to text."""
    codes = {folder: {p: lex_swift(t).code for p, t in files.items()} for folder, files in folders.items()}
    types = {folder: declared(list(files.values())) for folder, files in codes.items()}
    out = []
    for folder, files in codes.items():
        members, open_ended = types[folder]
        elsewhere = {n for other, (names, _) in types.items() if other != folder for n in names} - set(members)
        for path, code in sorted(files.items()):
            for m in USED.finditer(code):
                name, member = m[1], (m[2] or "").strip("`")
                at = f"{path}:{code.count(chr(10), 0, m.start()) + 1}"
                if name not in members:
                    if name.startswith("Storm") or name in elsewhere:
                        out.append(f"{at}: {name}: nothing in {folder} declares it")
                elif member and name not in open_ended and member not in members[name] | BUILT_IN:
                    out.append(f"{at}: {name}.{member}: {name} in {folder} has no {member}")
    return out


def main() -> int:
    root = Path(sys.argv[1] if len(sys.argv) > 1 else ".")
    folders = {f: {str(p.relative_to(root)): p.read_text(encoding="utf-8") for p in sorted((root / f).rglob("*.swift"))} for f in FOLDERS}
    found = problems(folders)
    print("\n".join(found) if found else f"ui helpers: {sum(map(len, folders.values()))} UI-test files, every helper is in its own target")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
