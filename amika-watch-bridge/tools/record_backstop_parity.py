"""Records what the phrase backstop (bridge/backstop.py) decides on its own vectors with the characters Python `re` and
ICU read differently put beside the words, for AmikaCore's CrisisBackstopNonASCIITests to replay on
CrisisBackstop.swift (docs/briefs/parity-guard.md, F-parity-1401).

The bases are every line of Fixtures/crisis_backstop.json (card, no_card, known_*, framed_*). The characters are
amika-brain's parity classes (tools/record_parity.py CLASSES: zero-width, soft hyphen, U+203F, U+FE0F/ZWJ emoji,
superscripts, combining and spacing marks, U+001C-1F). PLACED takes from each class one character per kind of
behaviour (a Unicode category, a character normalise drops, an emoji sequence): 14 of the 28, so the Swift suite reads
about 105,000 distinct lines, not 270,000 (all of them held the AmikaCore suite's timed tests off). Each goes at every
place `placements` names, in that order; the fixture keeps one "1" (card) or "0" (none) per placement, and the Swift
test builds the same lines. A seeded fuzz (1 to 4 characters anywhere, all 28) is kept as whole lines. All 28 at
every place agreed once, 272,328 lines (F-parity-04).

Writes AmikaCore/Tests/AmikaCoreTests/Fixtures/crisis_backstop_nonascii.json; `--check` exits 1 when that file is
behind backstop.py. Made-up text only.
"""
from __future__ import annotations

import ast
import json
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPO = ROOT.parent
sys.path.insert(0, str(ROOT))

from bridge import backstop  # noqa: E402

VECTORS = REPO / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "crisis_backstop.json"
OUT = REPO / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "crisis_backstop_nonascii.json"
RECORD_PARITY = REPO / "amika-brain" / "tools" / "record_parity.py"
GROUPS = ("card", "no_card", "known_false_cards", "known_misses", "framed_card", "framed_no_card")
SEED = 20261205
# One per kind of behaviour in each class: dropped by normalise (U+200B, soft hyphen, ZWJ), connector punctuation (Pc),
# a variation selector (Mn), emoji and an emoji with a skin tone, No and Nl numbers, Mn and Me marks, an Mc mark, and
# a separator Python's \s reads (U+001C).
PLACED = {
    "zero-width": ["\u200b"],
    "soft-hyphen": ["\xad"],
    "connector": ["\u203f"],
    "emoji-fe0f-zwj": ["\ufe0f", "\u200d", "\u2764\ufe0f", "\U0001F44D\U0001F3FD"],
    "superscript": ["\xb2", "\u2460", "\u2167"],
    "combining": ["\u0301", "\u20dd"],
    "spacing-mark": ["\u0903"],
    "py-space": ["\x1c"],
}
FUZZ = 3000


def classes() -> dict[str, list[str]]:
    """amika-brain's CLASSES, read from its source (one list of classes for both brains, without importing it)."""
    for node in ast.parse(RECORD_PARITY.read_text(encoding="utf-8")).body:
        if isinstance(node, ast.Assign) and any(isinstance(t, ast.Name) and t.id == "CLASSES" for t in node.targets):
            return ast.literal_eval(node.value)
    raise LookupError("CLASSES not found in amika-brain/tools/record_parity.py")


def placements(text: str, ch: str) -> list[str]:
    """`ch` at the start, at the end, before the closing stops, and for each word: after it, before it, and in place
    of the space after it. In this order, duplicates kept (CrisisBackstopNonASCIITests builds the same list)."""
    out = [ch + text, text + ch]
    stop = len(text.rstrip(".!?"))
    out.append(text[:stop] + ch + text[stop:])
    words = text.split(" ")
    for i in range(len(words)):
        out.append(" ".join(words[:i] + [words[i] + ch] + words[i + 1:]))
        out.append(" ".join(words[:i] + [ch + words[i]] + words[i + 1:]))
        if i + 1 < len(words):
            out.append(" ".join(words[:i + 1]) + ch + " ".join(words[i + 1:]))
    return out


def bases() -> list[str]:
    data = json.loads(VECTORS.read_text(encoding="utf-8"))
    out: list[str] = []
    for group in GROUPS:
        for item in data.get(group, []):
            text = item if isinstance(item, str) else item.get("text", "")
            if text and text not in out:
                out.append(text)
    return out


def build() -> dict:
    found = classes()
    chars = [ch for name in found for ch in found[name]]
    placed = [ch for name in PLACED for ch in PLACED[name]]
    lines = bases()
    rows = []
    for text in lines:
        flags = "".join("1" if backstop.matches(v) else "0" for ch in placed for v in placements(text, ch))
        rows.append({"text": text, "flags": flags})
    rng = random.Random(SEED)
    fuzz = set()
    while len(fuzz) < FUZZ:
        line = list(rng.choice(lines))
        for _ in range(rng.randint(1, 4)):
            line.insert(rng.randint(0, len(line)), rng.choice(chars))
        fuzz.add("".join(line))
    return {
        "about": ("bridge/backstop.py's verdicts on its vectors with odd characters placed (amika-watch-bridge/tools/"
                  "record_backstop_parity.py writes it; tests/test_backstop_nonascii.py fails while it is behind). "
                  "flags: one per placement, placed characters in order, CrisisBackstopNonASCIITests.placements order."),
        "classes": found,
        "placed": [{"class": name, "char": ch} for name in PLACED for ch in PLACED[name]],
        "bases": rows,
        "fuzz": [[line, backstop.matches(line)] for line in sorted(fuzz)],
    }


def dumped(data: dict) -> str:
    return json.dumps(data, ensure_ascii=False, indent=0) + "\n"


def main() -> int:
    text = dumped(build())
    if "--check" in sys.argv:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != text:
            print(f"{OUT.name} is behind bridge/backstop.py: run python tools/record_backstop_parity.py")
            return 1
        print(f"{OUT.name} is current")
        return 0
    OUT.write_text(text, encoding="utf-8")
    data = json.loads(text)
    flags = sum(len(r["flags"]) for r in data["bases"])
    cards = sum(r["flags"].count("1") for r in data["bases"]) + sum(1 for _, c in data["fuzz"] if c)
    print(f"wrote {len(data['bases'])} bases, {flags} placed lines and {len(data['fuzz'])} fuzz lines ({cards} cards) to {OUT.name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
