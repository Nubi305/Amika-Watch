"""Fails on an Apple product name in the text of an App Intent, App Shortcut or App Entity, which App Store Connect
refuses after the upload: every build from 15 to 21 was dropped for "ITMS-90626: Invalid Siri Support - App Intent
description 'Saves an idea for Amika. It is sent to your iPhone when it is near.' cannot contain 'iphone'" (Apple's
e-mail to the account holder, 2026-12-19; nothing in the workflow's log shows it). The words: iPhone, iPad, iPod,
Siri, Apple, watchOS, iOS, macOS, as whole words, any case. What is read: titles, descriptions, parameter titles and
their requestValueDialog, App Shortcut phrases and short titles, and display representations, in every app target's
Swift files that import AppIntents (tests are skipped). Text shown in the app's own views is not checked.

    python3 .github/scripts/lint_intent_text.py [repo root]     exit 1 with file:line and the word
"""
import re
import sys
from pathlib import Path

WORDS = re.compile(r"\b(iphone|ipad|ipod|siri|apple|watchos|ios|macos)\b", re.IGNORECASE)
# Lines that hold intent metadata, as Apple extracts it at build time (not dialogs a perform() returns at run time).
METADATA = re.compile(r"IntentDescription\(|static\s+(var|let)\s+(title|description)\b|@Parameter\(|phrases\s*:|"
                      r"shortTitle\s*:|DisplayRepresentation\(|typeDisplayRepresentation|caseDisplayRepresentations|"
                      r"requestValueDialog\s*:")
STRING = re.compile(r'"((?:[^"\\]|\\.)*)"')
APP_DIRS = ("AmikaPhone", "AmikaWatch", "AmikaShare", "AmikaWidgets", "AmikaComplication", "AmikaMac",
            "AmikaWatchFaces", "AmikaCore/Sources")


def problems(root: Path) -> list[str]:
    found = []
    for top in APP_DIRS:
        base = root / top
        if not base.exists():
            continue
        for path in sorted(base.rglob("*.swift")):
            rel = path.relative_to(root).as_posix()
            if "Tests/" in rel or rel.endswith("Tests.swift"):
                continue
            text = path.read_text(encoding="utf-8", errors="replace")
            if "import AppIntents" not in text:
                continue
            lines = text.splitlines()
            for i, line in enumerate(lines):
                code = line.split("//", 1)[0] if '"' not in line.split("//", 1)[0] else line
                if not METADATA.search(code):
                    continue
                # a phrases array or a description can run over a few lines: read until the brackets close
                chunk, depth, j = code, code.count("[") - code.count("]") + code.count("(") - code.count(")"), i
                while depth > 0 and j + 1 < len(lines) and j - i < 12:
                    j += 1
                    chunk += "\n" + lines[j]
                    depth += lines[j].count("[") - lines[j].count("]") + lines[j].count("(") - lines[j].count(")")
                for literal in STRING.findall(chunk):
                    hit = WORDS.search(literal)
                    if hit:
                        found.append(f"{rel}:{i + 1}: \"{literal}\" names {hit.group(0)!r}, which App Store Connect "
                                     "refuses in App Intent text (ITMS-90626): say it without the product name")
    return sorted(set(found))


def main(argv: list[str]) -> int:
    root = Path(argv[0]) if argv else Path(__file__).resolve().parents[2]
    found = problems(root)
    for line in found:
        print(line)
    if not found:
        print("App Intent text: no Apple product names")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
