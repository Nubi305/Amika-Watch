"""Builds AmikaCore/Sources/AmikaCore/Resources/given_names.txt: the closed list of given names that file after "call
me" when he types them in lower case ("call me alex"; D-431: a closed positive list, not an open class minus
exclusions). memory.py and MemoryRules.swift read the same file.

Run once, by hand, with the two public sources downloaded and unpacked:
  python3 -I tools/given_names.py <census dir> <wordnet dict dir> [--out PATH]
- <census dir>: dist.male.first and dist.female.first, the US Census 1990 given names (public domain), as shipped in
  PyPI `names` 0.3.0 (names/dist.*.first).
- <wordnet dict dir>: WordNet 3.1 (npm `wordnet-db` 3.1.14, dict/; WordNet licence, MIT package). A name that is
  also a common English word outside names is taken out when the list is made (round 19, D-422: precision first), by
  this closed test: WordNet has the word written in lower case, as one word, and its lower-case senses are tagged 3
  times or more in WordNet's sense-tagged corpus (index.sense: "mark" 75, "will" 31, "grace" 12, "honey" 15, "frank" 3
  go; "mike" 1, "jack" 0, "nick" 0, "john" 2 stay, being names far more often than words); or it is one of
  FUNCTION_WORDS below ("my", "else", "see"); or WordNet has it capitalised as a place or a group of people (noun.location,
  noun.group), tagged as such 3 times or more and nowhere as a person ("America" 40, "India" 5 go; "Austin",
  "Virginia", "Gary" stay).
Months, weekdays and memory.py's _NOT_NAMES are taken out too. Names stay in lower case, one a line, sorted.
(Round 18 took out only adjectives, adverbs and lower-case person nouns; fable-review-core found 97 of 320 common
words on that list.)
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
# Taken out when built: every word WordNet 3.1 (npm `wordnet-db` 3.1.14) writes in lower case and tags 3 times or more
# in its sense-tagged corpus, its places and groups tagged as often and never a person, a closed list of function words, the months, the weekdays and memory.py _NOT_NAMES (the
# test is in tools/given_names.py). Lower case, one a line; a name he types is matched with its accents taken off.
"""


FUNCTION_WORDS = frozenset("""i me my mine myself you your yours yourself he him his himself she her hers herself it its itself
we us our ours they them their theirs this that these those a an the and but or nor so yet for of in on at by to from up
down out off over under with without into onto upon about above below between among through during before after since
until till while if unless because though although as than then else also too very just only even still not no yes do
does did done be is am are was were been being have has had having will would shall should can could may might must
ought here there where when why how what which who whom whose all any both each every few more most other some such own
same see""".split())
# A lower-case word tagged this many times or more in WordNet's sense-tagged corpus is a common English word.
COMMON = 3


def _talk_words(wordnet: Path) -> set[str]:
    """The common words: every one-word form WordNet writes in lower case whose lower-case senses are tagged at least
    COMMON times in its sense-tagged corpus (index.sense, the SemCor counts); a place or a group of people it writes
    capitalised (noun.location, noun.group), tagged as such COMMON times or more and nowhere a person (noun.person);
    and FUNCTION_WORDS."""
    lower_in: dict[tuple[str, str], set[str]] = {}  # (part of speech, synset offset) -> the words it writes in lower case
    place_in: dict[str, set[str]] = {}  # noun synset offset -> the places and groups it writes capitalised
    persons: set[str] = set()
    for pos, mark in (("noun", "n"), ("verb", "v"), ("adj", "a"), ("adv", "r")):
        for line in (wordnet / f"data.{pos}").read_text(encoding="utf-8").splitlines():
            if line.startswith(" ") or not line.strip():
                continue
            p = line.split()
            lexfile = int(p[1])
            for i in range(int(p[3], 16)):
                word = p[4 + 2 * i].split("(")[0]  # an adjective's marker, "(a)", is not part of the word
                if "_" in word or "-" in word:
                    continue
                if word.islower():
                    lower_in.setdefault((mark, p[0]), set()).add(word)
                elif pos == "noun" and lexfile in (14, 15):  # noun.group, noun.location
                    place_in.setdefault(p[0], set()).add(word.lower())
                elif pos == "noun" and lexfile == 18:  # noun.person
                    persons.add(word.lower())
    tagged: dict[str, int] = {}
    placed: dict[str, int] = {}
    kinds = {"1": "n", "2": "v", "3": "a", "4": "r", "5": "a"}  # a sense key's synset type (5: a satellite adjective)
    for line in (wordnet / "index.sense").read_text(encoding="utf-8").splitlines():
        key, offset, _, count = line.split()
        lemma, kind = key.split("%")[0], kinds[key.split("%")[1][0]]
        if lemma in lower_in.get((kind, offset), ()):  # the sense written in lower case, not "John" or "Mark" the name
            tagged[lemma] = tagged.get(lemma, 0) + int(count)
        elif kind == "n" and lemma in place_in.get(offset, ()):
            placed[lemma] = placed.get(lemma, 0) + int(count)
    common = {w for w, n in tagged.items() if n >= COMMON}
    places = {w for w, n in placed.items() if n >= COMMON} - persons
    return common | places | FUNCTION_WORDS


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
