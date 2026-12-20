"""Writes the phrase backstop's patterns into AmikaCore (CrisisBackstop.swift, between the GENERATED markers), so the
iPhone runs the same rule as bridge/backstop.py. Run after changing FRAMES, PHRASES, EXCEPTIONS, MEANS, HARM_DETAILS, HARM_WITH_MEANS, MASKS, CONFUSABLES,
DOTTED or SPACED:

  python tools/gen_backstop_swift.py

tests/test_backstop.py fails while the Swift file is behind.
"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from bridge import backstop  # noqa: E402

SWIFT = ROOT.parent / "AmikaCore" / "Sources" / "AmikaCore" / "CrisisBackstop.swift"
BEGIN, END = "    // BEGIN GENERATED (tools/gen_backstop_swift.py)\n", "    // END GENERATED\n"


def literal(pattern: str) -> str:
    if '"#' in pattern:
        raise ValueError("a pattern holds \"# and cannot be a Swift raw string")
    return f'        #"{pattern}"#,\n'


def chars(text: str) -> str:
    return ", ".join(f'"\\u{{{ord(c):04X}}}"' for c in text)


def block() -> str:
    return (BEGIN
            + f"    static let maxCharacters = {backstop.MAX_CHARS}\n"
            + f"    static let apostrophes: Set<Character> = [{chars(backstop._APOSTROPHES)}]\n"
            + f"    static let invisible: Set<Character> = [{chars(backstop._INVISIBLE)}]\n"
            + f"    static let spaces: Set<Character> = [{chars(backstop._SPACES)}]\n"
            + f"    static let masks: Set<Character> = [{chars(backstop.MASKS)}]\n"
            + "    static let confusables: [Unicode.Scalar: Unicode.Scalar] = [\n"
            + "".join(f'        "\\u{{{ord(k):04X}}}": "{v}",\n' for k, v in backstop.CONFUSABLES.items()) + "    ]\n"
            + f"    static let dottedPattern = #\"{backstop.DOTTED}\"#\n"
            + f"    static let spacedPattern = #\"{backstop.SPACED}\"#\n"
            + f"    static let frameReplacement = \"{backstop.FRAME_AS}\"\n"
            + "    static let framePatterns: [String] = [\n" + "".join(literal(p) for p in backstop.FRAMES) + "    ]\n"
            + "    static let exceptionPatterns: [String] = [\n" + "".join(literal(p) for p in backstop.EXCEPTIONS) + "    ]\n"
            + "    static let phrasePatterns: [String] = [\n" + "".join(literal(p) for p in backstop.PHRASES) + "    ]\n"
            + "    static let meansPatterns: [String] = [\n" + "".join(literal(p) for p in backstop.MEANS) + "    ]\n"
            + "    static let harmDetailPatterns: [String] = [\n" + "".join(literal(p) for p in backstop.HARM_DETAILS) + "    ]\n"
            + "    static let harmWithMeansPatterns: [String] = [\n" + "".join(literal(p) for p in backstop.HARM_WITH_MEANS) + "    ]\n"
            + END)


def current() -> str:
    text = SWIFT.read_text(encoding="utf-8")
    return text[text.index(BEGIN):text.index(END) + len(END)]


def main() -> int:
    text = SWIFT.read_text(encoding="utf-8")
    start, end = text.index(BEGIN), text.index(END) + len(END)
    SWIFT.write_text(text[:start] + block() + text[end:], encoding="utf-8")
    print(f"wrote {len(backstop.FRAMES)} frames, {len(backstop.PHRASES)} phrases and {len(backstop.EXCEPTIONS)} exceptions to {SWIFT.name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
