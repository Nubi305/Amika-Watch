"""Builds AmikaCore/Sources/AmikaCore/Resources/given_names.txt: the closed list of given names that file after "call
me" when he types them in lower case ("call me alex"; D-431: a closed positive list, not an open class minus
exclusions). memory.py and MemoryRules.swift read the same file.

Run once, by hand, with the two public sources downloaded and unpacked:
  python3 -I tools/given_names.py <census dir> <wordnet dict dir> [--out PATH]
- <census dir>: dist.male.first and dist.female.first, the US Census 1990 given names (public domain), as shipped in
  PyPI `names` 0.3.0 (names/dist.*.first).
- <wordnet dict dir>: WordNet 3.1 (npm `wordnet-db` 3.1.14, dict/; WordNet licence, MIT package). The words he could
  say after "call me" as talk are taken out when the list is made, so the list holds names only: every adjective and
  adverb ("frank", "sunny", "honey"), and every noun whose first, most frequent sense is a word for a person in lower
  case ("angel", "baby", "dean"). A name that is also a thing ("jack", "bill", "grace", "john") stays: "call me jack"
  is said of a name.
Months, weekdays and memory.py's _NOT_NAMES are taken out too. Names stay in lower case, one a line, sorted.
(The first draft took out every lower-case Hunspell word: that took john, peter, mike and tom out too.)
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "AmikaCore/Sources/AmikaCore/Resources/given_names.txt"
MONTHS = "january february march april may june july august september october november december".split()

HEADER = """# Given names that file after "call me" in lower case ("call me alex"): memory.py and MemoryRules.swift read
# this file. Built by tools/given_names.py; do not edit by hand.
# Source: US Census 1990 given names (male and female first names; public domain), via PyPI `names` 0.3.0.
# Taken out when built: WordNet 3.1's adjectives and adverbs and the nouns whose first sense is a person in lower case
# (npm `wordnet-db` 3.1.14), the months, the weekdays and memory.py _NOT_NAMES. Lower case, one a line; a name he
# types is matched with its accents taken off.
"""


def _index(wordnet: Path, pos: str) -> dict[str, list[str]]:
    """WordNet's index.<pos>: lemma -> synset offsets, most frequent sense first."""
    out = {}
    for line in (wordnet / f"index.{pos}").read_text(encoding="utf-8").splitlines():
        if line.startswith(" ") or not line.strip():
            continue
        p = line.split()
        out[p[0]] = p[4 + int(p[3]) + 2:]
    return out


def _talk_words(wordnet: Path) -> set[str]:
    """Adjectives, adverbs, and nouns whose first sense is a person written in lower case."""
    lexfile, forms = {}, {}
    for line in (wordnet / "data.noun").read_text(encoding="utf-8").splitlines():
        if line.startswith(" ") or not line.strip():
            continue
        p = line.split()
        lexfile[p[0]] = int(p[1])
        forms[p[0]] = {p[4 + 2 * i] for i in range(int(p[3], 16))}
    persons = {w for w, offs in _index(wordnet, "noun").items()
               if offs and lexfile.get(offs[0]) == 18 and w in forms[offs[0]]}  # 18: noun.person
    return set(_index(wordnet, "adj")) | set(_index(wordnet, "adv")) | persons


def build(census: Path, wordnet: Path) -> list[str]:
    sys.path.insert(0, str(ROOT / "amika-brain"))
    from amika_brain.memory import _NOT_NAMES, _WEEKDAYS  # noqa: PLC0415 (the list's own source)

    names: set[str] = set()
    for part in ("dist.male.first", "dist.female.first"):
        for line in (census / part).read_text(encoding="ascii").splitlines():
            if line.split():
                names.add(line.split()[0].lower())
    drop = _talk_words(wordnet) | set(MONTHS) | set(_WEEKDAYS) | set(_NOT_NAMES)
    return sorted(n for n in names if n.isascii() and n.isalpha() and n not in drop)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("census", type=Path)
    ap.add_argument("wordnet", type=Path)
    ap.add_argument("--out", type=Path, default=OUT)
    a = ap.parse_args()
    names = build(a.census, a.wordnet)
    a.out.parent.mkdir(parents=True, exist_ok=True)
    a.out.write_text(HEADER + "".join(n + "\n" for n in names), encoding="utf-8")
    print(f"{len(names)} names, {a.out.stat().st_size} bytes -> {a.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
