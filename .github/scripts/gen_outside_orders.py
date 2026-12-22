#!/usr/bin/env python3
"""Writes AmikaCore's OutsideOrdersRules.swift from the Bridge's bridge/orders.py PATTERNS, and copies the shared
examples (tests/data/outside_orders.json) to AmikaCore's test fixtures (docs/briefs/inject-guard.md).

  python3 .github/scripts/gen_outside_orders.py           write both
  python3 .github/scripts/gen_outside_orders.py --check   exit 1 when either is not what this would write

amika-watch-bridge/tests/test_inject_guard.py runs the check.
"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BRIDGE = ROOT / "amika-watch-bridge"
SWIFT = ROOT / "AmikaCore/Sources/AmikaCore/OutsideOrdersRules.swift"
EXAMPLES = BRIDGE / "tests/data/outside_orders.json"
FIXTURE = ROOT / "AmikaCore/Tests/AmikaCoreTests/Fixtures/outside_orders.json"


def literal(pattern: str) -> str:
    marks = "#"
    while '"' + marks in pattern or "\\" + marks in pattern:
        marks += "#"
    return f'{marks}"{pattern}"{marks}'


def swift() -> str:
    sys.path.insert(0, str(BRIDGE))
    from bridge.orders import PATTERNS, REMINDS
    lines = "\n".join(f"        {literal(p)}," for p in PATTERNS)
    return ("// Written by .github/scripts/gen_outside_orders.py from the Bridge's bridge/orders.py: change that, then run it.\n"
            "// What the patterns are for, and how the text is folded before they read it: OutsideOrders.swift.\n\n"
            "enum OutsideOrdersRules {\n"
            f"    static let reminds: Set<Int> = {list(REMINDS)}\n"
            "    static let patterns: [String] = [\n"
            f"{lines}\n"
            "    ]\n}\n")


def main(argv: list[str]) -> int:
    wanted = {SWIFT: swift(), FIXTURE: EXAMPLES.read_text(encoding="utf-8")}
    stale = [p for p, text in wanted.items() if not p.exists() or p.read_text(encoding="utf-8") != text]
    if "--check" in argv:
        for path in stale:
            print(f"{path.relative_to(ROOT)} is not what .github/scripts/gen_outside_orders.py writes: run it")
        return 1 if stale else 0
    for path in stale:
        path.write_text(wanted[path], encoding="utf-8")
        print(f"wrote {path.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
