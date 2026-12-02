"""Writes the medical rule's patterns into AmikaCore (MedicalRule.swift, between the GENERATED markers), so a reply
made on the iPhone (Amika Lite) follows the same rule as bridge/medical.py. Run after changing MEDICAL or
_MEDICAL_IDIOMS:

  python tools/gen_medical_swift.py

tests/test_seam_medical_on_lite.py fails while the Swift file is behind.
"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from bridge import medical  # noqa: E402

SWIFT = ROOT.parent / "AmikaCore" / "Sources" / "AmikaCore" / "MedicalRule.swift"
BEGIN, END = "    // BEGIN GENERATED (tools/gen_medical_swift.py)\n", "    // END GENERATED\n"
MAX_CHARS = 2000  # is_medical reads text[:2000]


def literal(name: str, pattern: str) -> str:
    if '"#' in pattern:
        raise ValueError("a pattern holds \"# and cannot be a Swift raw string")
    return f'    static let {name} = #"{pattern}"#\n'


def block() -> str:
    return (BEGIN
            + f"    static let maxCharacters = {MAX_CHARS}\n"
            + literal("idiomsPattern", medical._MEDICAL_IDIOMS.pattern)
            + literal("medicalPattern", medical.MEDICAL.pattern)
            + END)


def current() -> str:
    text = SWIFT.read_text(encoding="utf-8")
    return text[text.index(BEGIN):text.index(END) + len(END)]


def main() -> int:
    text = SWIFT.read_text(encoding="utf-8")
    start, end = text.index(BEGIN), text.index(END) + len(END)
    SWIFT.write_text(text[:start] + block() + text[end:], encoding="utf-8")
    print(f"wrote the medical rule to {SWIFT.name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
