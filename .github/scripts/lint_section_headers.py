#!/usr/bin/env python3
"""Every iPhone List or Form section header draws palette text (`.amikaText`), not the system header grey.

ci-green: the first header of a pushed Settings screen ('Voice', 'Report', 'Gmail', frame (16, 157.7, 370, 44)) and
'Watch Talk' failed Apple's contrast audit in every CI run from 50428334251 to 50477846239, while the one header already
in `.amikaText` ('On this Wi-Fi') passed. So in AmikaPhone:
- a section titled in its initialiser is `Section(amika: …)` (AmikaSectionHeader), never `Section("…")` or `Section(name)`;
- a `header: { … }` closure gives its text a palette colour (`.foregroundStyle(.amikaText)`, or the Memory screen's own
  `colors.text`) or uses `AmikaSectionHeader`.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TITLED = re.compile(r"\bSection\((?!amika:|content:|header:|footer:|isExpanded:)[^)]*\)\s*\{")


def closure(text: str, start: int) -> str:
    """The text of the brace block that opens at text[start] ('{')."""
    depth = 0
    for i in range(start, len(text)):
        depth += {"{": 1, "}": -1}.get(text[i], 0)
        if depth == 0:
            return text[start:i + 1]
    return text[start:]


def problems(path: Path) -> list[str]:
    text = path.read_text(encoding="utf-8")
    name = path.relative_to(ROOT) if path.is_relative_to(ROOT) else path
    out = []
    for m in TITLED.finditer(text):
        line = text.count("\n", 0, m.start()) + 1
        out.append(f"{name}:{line}: {m.group(0).strip()} draws the system header grey: Section(amika: …)")
    for m in re.finditer(r"\bheader:\s*\{", text):
        block = closure(text, m.end() - 1)
        if "Text(" in block and "foregroundStyle(" not in block and "AmikaSectionHeader" not in block:
            line = text.count("\n", 0, m.start()) + 1
            out.append(f"{name}:{line}: a section header in the system grey: .foregroundStyle(.amikaText)")
    return out


def main(root: Path = ROOT / "AmikaPhone") -> int:
    found = [p for f in sorted(root.rglob("*.swift")) for p in problems(f)]
    for p in found:
        print(p)
    print(f"lint_section_headers: {len(found)} problem(s)")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
