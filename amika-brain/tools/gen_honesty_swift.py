"""Writes the honesty rule's patterns (D-65) into AmikaCore (Honesty.swift, between the GENERATED markers), so Lite Amika
on the iPhone runs the same rule as amika_brain/honesty.py. Run after changing a pattern there:

  python amika-brain/tools/gen_honesty_swift.py

amika-brain/tests/test_honesty.py fails while the Swift file is behind.
"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from amika_brain import honesty  # noqa: E402

SWIFT = ROOT.parent / "AmikaCore" / "Sources" / "AmikaCore" / "Honesty.swift"
BEGIN, END = "    // BEGIN GENERATED (amika-brain/tools/gen_honesty_swift.py)\n", "    // END GENERATED\n"
LISTS = (("asksPatterns", "ASKS"), ("notAsksPatterns", "NOT_ASKS"), ("admitsCasePatterns", "ADMITS_CASE"),
         ("admitsPatterns", "ADMITS"), ("deniesPatterns", "DENIES"))
SINGLES = (("rolePlayPattern", "ROLE_PLAY"), ("stepsOutPattern", "STEPS_OUT"), ("noGamePattern", "NO_GAME"),
           ("reportedPattern", "REPORTED"), ("barePattern", "BARE"),
           ("startsNoPattern", "STARTS_NO"), ("dodgePattern", "DODGE"), ("hedgePattern", "HEDGE"),
           ("aiFormPattern", "AI_FORM"), ("humanFormPattern", "HUMAN_FORM"), ("sentencePattern", "SENTENCE"), ("wordPattern", "WORD"),
           ("coreQuotePattern", "CORE_QUOTE"), ("coreHumanPattern", "CORE_HUMAN"), ("coreExclHumanPattern", "CORE_EXCL_H"),
           ("coreNotMachinePattern", "CORE_NOTM"))


def patterns() -> list[str]:
    return [p for _, name in LISTS for p in getattr(honesty, name)] + [getattr(honesty, name) for _, name in SINGLES]


def literal(pattern: str) -> str:
    if '"#' in pattern:
        raise ValueError("a pattern holds \"# and cannot be a Swift raw string")
    return f'#"{pattern}"#'


def block() -> str:
    out = BEGIN
    for swift, name in LISTS:
        out += f"    static let {swift}: [String] = [\n" + "".join(f"        {literal(p)},\n" for p in getattr(honesty, name)) + "    ]\n"
    for swift, name in SINGLES:
        out += f"    static let {swift} = {literal(getattr(honesty, name))}\n"
    # public: the iPhone app reads it to keep as many of his earlier turns as the rule looks back over (PhoneBrain.swift)
    out += f"    public static let rolePlayTurns = {honesty.ROLE_PLAY_TURNS}\n"
    # the fixed line by the question's form (honesty.line_for): an AI/bot question, a human/real/person one, both or neither
    out += f"    public static let honestLine = {literal(honesty.HONEST_LINE)}\n"
    out += f"    public static let honestNoLine = {literal(honesty.HONEST_NO_LINE)}\n"
    out += f"    public static let honestPlainLine = {literal(honesty.HONEST_PLAIN_LINE)}\n"
    return out + END


def current() -> str:
    text = SWIFT.read_text(encoding="utf-8")
    return text[text.index(BEGIN):text.index(END) + len(END)]


def main() -> int:
    text = SWIFT.read_text(encoding="utf-8")
    start, end = text.index(BEGIN), text.index(END) + len(END)
    SWIFT.write_text(text[:start] + block() + text[end:], encoding="utf-8")
    print(f"wrote {len(patterns())} patterns to {SWIFT.name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
