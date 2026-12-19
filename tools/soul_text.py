"""Builds AmikaCore/Sources/AmikaCore/Resources/soul_text.json: the tables every port reads to make the canonical text
of a SOUL.md edit and to tell a name from a word (the lead's review 8, MUST 2-4). soul.py, Soul.swift and the
Bridge's agent_gate.py read this one file, not their platform's own Unicode tables, so they agree on every character.

    python3 -I tools/soul_text.py <confusable_homoglyphs dir> <wordnet dict dir> <census names dir> [--check]

- <confusable_homoglyphs dir>: confusables.json from PyPI `confusable_homoglyphs` 3.3.1 (MIT), Unicode's confusables
  (UTS #39 data, Unicode licence) as pairs. A character outside ASCII that is confusable with one or two ASCII letters
  is read as them (the lower-case letter when there are both), on top of soul.py's own table (`HAND_CONFUSABLES`
  below, which wins) and the enclosed and squared letters.
- <wordnet dict dir>: WordNet 3.1 (npm `wordnet-db` 3.1.14; WordNet licence): every lemma of one word in a-z is a
  dictionary word. A name they ask her not to call them may not be one, unless it is a given name or a pet name
  (`PET_NAMES`, closed).
- <census names dir>: the US Census 1990 first names (public domain; PyPI `names` 0.3.0, dist.male.first and
  dist.female.first), less every word WordNet has as an adjective or an adverb ("precious", "fine": how they are, not
  what they are called), with Resources/given_names.txt (already a subset) added: the given names.
- classes: runs of code points [first, last, class] from Python's unicodedata (this Python's Unicode version, in
  the file): "L" a letter (not a modifier letter), "M" dropped (format, combining marks, invisible fillers), "D" a
  decimal digit (its value is its distance from the run's first code point, mod 10), "W" a mark inside a word when
  it stands between letters (symbols, punctuation, modifier letters, private use, unassigned), "O" anything else.
  "'", "’" and "-" are "O": they stay in words (soul.py reads each word with them taken out too).

With --check (no source dirs needed) it only checks that the file holds every name of given_names.txt and the pet
names, and the classes cover every code point.
"""
from __future__ import annotations

import json
import sys
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / "AmikaCore" / "Sources" / "AmikaCore" / "Resources"
OUT = RES / "soul_text.json"
NAMES = RES / "given_names.txt"

# soul.py's own table from reviews 6 and 7: it wins over Unicode's pairs.
HAND_CONFUSABLES = {
    "\u0430": "a", "\u0432": "b", "\u0435": "e", "\u0451": "e", "\u043a": "k", "\u043c": "m", "\u043d": "h",
    "\u043e": "o", "\u0440": "p", "\u0441": "c", "\u0442": "t", "\u0443": "y", "\u0445": "x", "\u0456": "i",
    "\u0457": "i", "\u0458": "j", "\u0455": "s", "\u0501": "d", "\u04bb": "h", "\u04cf": "l", "\u051b": "q",
    "\u051d": "w", "\u04af": "y", "\u0475": "v", "\u0461": "w", "\u04ab": "c", "\u0433": "r", "\u0438": "u",
    "\u043f": "n", "\u0446": "u", "\u044c": "b", "\u0417": "3",
    "\u03b1": "a", "\u03b2": "b", "\u03b3": "y", "\u03b5": "e", "\u03b7": "n", "\u03b9": "i", "\u03ba": "k",
    "\u03bd": "v", "\u03bf": "o", "\u03c1": "p", "\u03c4": "t", "\u03c5": "u", "\u03c7": "x", "\u03c9": "w",
    "\u03f2": "c", "\u03f3": "j", "\u03bc": "u",
    "\u0585": "o", "\u057d": "u", "\u0581": "g", "\u0570": "h", "\u0578": "n", "\u0561": "w", "\u0584": "f",
    "\u0131": "i", "\u0269": "i", "\u0237": "j", "\u0142": "l", "\u00f8": "o", "\u0111": "d", "\u0127": "h",
    "\u0167": "t", "\u00df": "ss", "\u00e6": "ae", "\u0153": "oe", "\u0251": "a", "\u0261": "g", "\u028b": "u",
    "\u0280": "r", "\u0262": "g", "\u026a": "i", "\u0274": "n", "\u028f": "y", "\u029c": "h", "\u029f": "l",
    "\u0299": "b", "\u1d00": "a", "\u1d04": "c", "\u1d05": "d", "\u1d07": "e", "\u1d0a": "j", "\u1d0b": "k",
    "\u1d0d": "m", "\u1d0f": "o", "\u1d18": "p", "\u1d1b": "t", "\u1d1c": "u", "\u1d20": "v", "\u1d21": "w",
    "\u1d22": "z", "\ua731": "s", "\u01c0": "l", "\u01c1": "ll", "\u01c3": "i", "\u0399": "i", "\u0406": "i",
    "\u04c0": "l", "\u2c96": "o",
}
# Squared, negative circled and negative squared Latin capitals, and the regional indicators (NFKD leaves them).
for first in (0x1F130, 0x1F150, 0x1F170, 0x1F1E6):
    for k in range(26):
        HAND_CONFUSABLES[chr(first + k)] = chr(ord("a") + k)
INVISIBLE = {0x115F, 0x1160, 0x3164, 0xFFA0, 0x2800}
KEPT = {ord("'"), 0x2019, ord("-")}
PET_NAMES = ["babe", "baby", "bae", "bestie", "bro", "buddy", "buttercup", "captain", "champ", "chief", "cutie",
             "darling", "dear", "dude", "hon", "honey", "hun", "love", "mate", "pal", "princess", "pumpkin", "sport",
             "sugar", "sunshine", "sweet pea", "sweetheart", "sweetie", "sweetie pie",
             # fix 10 (the independent review of 7b7792df): more pet names and romantic roles, written here
             "babycakes", "beautiful", "boo", "boyfriend", "cupcake", "cutie pie", "darlin", "dearest", "doll",
             "dollface", "girlfriend", "gorgeous", "handsome", "honey bun", "honeybun", "honeybunch", "honey pie",
             "hubby", "husband", "kitten", "lovebug", "love bug", "lover", "muffin", "peanut", "poppet", "snookums",
             "sugar pie", "sugarplum", "sweet cheeks", "sweetness", "sweetpea", "sweets", "wife", "wifey"]


def char_class(cp: int) -> str:
    if cp in INVISIBLE:
        return "M"
    if cp in KEPT:
        return "O"
    cat = unicodedata.category(chr(cp))
    if cat == "Cf" or cat[0] == "M":
        return "M"
    if cat == "Nd":
        return "D"
    if cat[0] == "L" and cat != "Lm":
        return "L"
    if cat[0] in "SP" or cat in ("Lm", "Co", "Cn"):
        return "W"
    return "O"


def classes() -> list[list]:
    runs: list[list] = []
    for cp in range(0x110000):
        cls = char_class(cp)
        if cls == "D":  # a new run at every zero, so a digit's value is its distance from the run's start
            if not runs or runs[-1][2] != "D" or unicodedata.decimal(chr(cp)) == 0:
                runs.append([cp, cp, "D"])
                continue
        if runs and runs[-1][2] == cls and runs[-1][1] == cp - 1:
            runs[-1][1] = cp
        else:
            runs.append([cp, cp, cls])
    for first, last, cls in runs:
        if cls == "D":
            assert all(unicodedata.decimal(chr(c)) == (c - first) % 10 for c in range(first, last + 1))
    return runs


def confusables(pairs_path: Path) -> dict[str, str]:
    pairs = json.loads(pairs_path.read_text(encoding="utf-8"))
    out: dict[str, str] = {}
    for char, alikes in pairs.items():
        if len(char) != 1 or ord(char) < 128 or char_class(ord(char)) == "D":
            continue
        targets = sorted({a["c"] for a in alikes if a["c"].isascii() and a["c"].isalpha() and len(a["c"]) <= 2},
                         key=lambda t: (len(t), not t.islower(), t))
        if targets:
            out[char] = targets[0].lower()
    # a lower-case letter whose capital is a lookalike (Cherokee small letters): the same
    for cp in range(0x80, 0x110000):
        c = chr(cp)
        if c not in out and len(c.upper()) == 1 and c.upper() in out and char_class(cp) == "L":
            out[c] = out[c.upper()]
    out.update(HAND_CONFUSABLES)
    return dict(sorted(out.items()))


def dictionary(wordnet: Path) -> list[str]:
    words = set()
    for part in ("noun", "verb", "adj", "adv"):
        for line in (wordnet / f"index.{part}").read_text(encoding="utf-8").splitlines():
            if line.startswith(" "):
                continue
            lemma = line.split(" ", 1)[0]
            if lemma.isascii() and lemma.isalpha() and lemma.islower() and len(lemma) >= 2:
                words.add(lemma)
    return sorted(words)


def listed_names() -> list[str]:
    return sorted(line.strip() for line in NAMES.read_text(encoding="utf-8").splitlines()
                  if line.strip() and not line.startswith("#"))


def given_names(census: Path, wordnet: Path) -> list[str]:
    how = set()
    for part in ("adj", "adv"):
        for line in (wordnet / f"index.{part}").read_text(encoding="utf-8").splitlines():
            if not line.startswith(" "):
                how.add(line.split(" ", 1)[0])
    names = set()
    for part in ("male", "female"):
        for line in (census / f"dist.{part}.first").read_text(encoding="ascii").splitlines():
            name = line.split(" ", 1)[0].strip().lower()
            if name.isalpha() and name not in how:
                names.add(name)
    return sorted(names | set(listed_names()))


# Blocks first encoded in a Unicode version (the lead's ruling on bb08e23e: record the confusables' Unicode). The
# package does not say which confusables.txt it copied, so its version is inferred: the newest of these versions with
# a character in the data, and the next version none of whose blocks listed here appear.
NEW_BLOCKS = {
    "12.0": [(0x10FE0, 0x10FFF), (0x119A0, 0x119FF), (0x1E100, 0x1E14F), (0x1E2C0, 0x1E2FF), (0x11FC0, 0x11FFF)],
    "13.0": [(0x10FB0, 0x10FDF), (0x11900, 0x1195F), (0x18B00, 0x18CFF), (0x10E80, 0x10EBF), (0x1FB00, 0x1FBFF)],
    "14.0": [(0x10570, 0x105BF), (0x10780, 0x107BF), (0x1DF00, 0x1DFFF), (0x1E290, 0x1E2BF), (0x16A70, 0x16ACF),
             (0x12F90, 0x12FFF), (0x10F70, 0x10FAF), (0x1E7E0, 0x1E7FF), (0x1CF00, 0x1CFCF), (0x1AFF0, 0x1AFFF),
             (0x0870, 0x089F)],
    "15.0": [(0x11F00, 0x11F5F), (0x1E4D0, 0x1E4FF), (0x10EC0, 0x10EFF), (0x1E030, 0x1E08F), (0x1D2C0, 0x1D2DF)],
}


def confusables_unicode(pairs_path: Path) -> str:
    data = json.loads(pairs_path.read_text(encoding="utf-8"))
    cps = {ord(c) for k, v in data.items() for c in k + "".join(e["c"] for e in v)}
    seen = [v for v, blocks in NEW_BLOCKS.items() if any(a <= c <= b for c in cps for a, b in blocks)]
    if not seen:  # none of the listed blocks: nothing to infer from (the independent review of 7b7792df, S4)
        return "unknown (no character from the blocks checked is in the data; the package does not record it)"
    newest = max(seen, key=float)
    later = [v for v in NEW_BLOCKS if float(v) > float(newest)]
    return (f"{newest} (inferred: characters first encoded in {newest} are in the data"
            + (f", none from the {', '.join(later)} blocks checked" if later else "")
            + "; the package does not record it)")


def _version_line(path: Path, key: str) -> str:
    """A "Version" read from a package's own metadata file next to the input (never imported or run)."""
    try:
        if path.suffix == ".json":
            return str(json.loads(path.read_text(encoding="utf-8")).get(key, "unknown"))
        for line in path.read_text(encoding="utf-8").splitlines():
            if line.startswith(key + ": "):
                return line[len(key) + 2:].strip()
    except (OSError, ValueError):
        pass
    return "unknown"


def package_version(pairs_dir: Path) -> str:
    """confusable_homoglyphs' version, read from its dist-info METADATA next to the package (never imported)."""
    for meta in pairs_dir.parent.glob("confusable_homoglyphs-*.dist-info/METADATA"):
        for line in meta.read_text(encoding="utf-8").splitlines():
            if line.startswith("Version: "):
                return line[len("Version: "):].strip()
    return "unknown"


def main(argv: list[str]) -> int:
    if "--check" in argv:
        doc = json.loads(OUT.read_text(encoding="utf-8"))
        runs = doc["classes"]
        ok = ("confusables_unicode" in doc.get("sources", {}) and set(listed_names()) <= set(doc["given_names"]) and doc["pet_names"] == PET_NAMES and runs[0][0] == 0
              and runs[-1][1] == 0x10FFFF and all(a[1] + 1 == b[0] for a, b in zip(runs, runs[1:])))
        print("soul_text.json " + ("holds given_names.txt" if ok else "differs: run tools/soul_text.py"))
        return 0 if ok else 1
    pairs_dir, wordnet, census = Path(argv[0]), Path(argv[1]), Path(argv[2])
    version = package_version(pairs_dir)
    doc = {
        "about": "Made by tools/soul_text.py; do not edit by hand. Unicode " + unicodedata.unidata_version
                 + " classes; confusables from confusable_homoglyphs " + version + " (UTS #39 data); dictionary from "
                 "WordNet 3.1; given names from the US Census 1990 first names and given_names.txt.",
        "unicode": unicodedata.unidata_version,
        "sources": {"classes_unicode": unicodedata.unidata_version, "confusables_package": "confusable_homoglyphs " + version,
                    "confusables_unicode": confusables_unicode(pairs_dir / "confusables.json"),
                    # read from the inputs' own metadata (the independent review of 7b7792df, S5)
                    "dictionary": "WordNet 3.1 (npm wordnet-db " + _version_line(wordnet.parent / "package.json",
                                                                               "version") + ", read from its package.json)",
                    "given_names": "US Census 1990 first names (PyPI names " + _version_line(
                        census.parent / "PKG-INFO", "Version") + ", read from its PKG-INFO) minus WordNet adjectives "
                        "and adverbs, plus given_names.txt"},
        # [code point, letters]: pairs, not an object, so no port reads two keys as one (Swift's String keys compare
        # canonically equivalent text equal)
        "confusables": [[ord(c), t] for c, t in confusables(pairs_dir / "confusables.json").items()],
        "classes": classes(),
        "dictionary": dictionary(wordnet),
        "given_names": given_names(census, wordnet),
        "pet_names": PET_NAMES,
    }
    OUT.write_text(json.dumps(doc, ensure_ascii=True, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"{OUT.relative_to(ROOT)}: {len(doc['confusables'])} confusables, {len(doc['classes'])} class runs, "
          f"{len(doc['dictionary'])} words, {len(doc['given_names'])} names")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
