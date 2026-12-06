"""Count how the intent head's made-up lines overlap the test sets, without showing any test text.

    python tools/intent_overlap.py FILE.tsv [FILE.tsv ...]

It reads the test sets the head must never be trained or tuned on (the word rules' held-out sets and the reviewer's
rounds 8 to 10: AmikaCore/Tests/AmikaCoreTests/Fixtures/hands_talk_sets.json, MacNeedHeldOutTests.swift,
WordRulesPrecisionFirstTests.swift, and docs/reviews/tests-on-lead/ on origin/claude/v15-fable-review-app), takes every
quoted string from them, and prints only counts and the line numbers of OUR lines that match: exact (after case and
punctuation are dropped) or sharing any run of 5 words. With --drop it rewrites our files without those lines.
"""
from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
LOCAL = ("AmikaCore/Tests/AmikaCoreTests/Fixtures/hands_talk_sets.json",
         "AmikaCore/Tests/AmikaCoreTests/MacNeedHeldOutTests.swift",
         "AmikaCore/Tests/AmikaCoreTests/WordRulesPrecisionFirstTests.swift")
REVIEW_REF, REVIEW_DIR = "origin/claude/v15-fable-review-app", "docs/reviews/tests-on-lead/"
N = 5


def words(text: str) -> list[str]:
    return re.findall(r"[a-z0-9']+", text.lower().replace("’", "'"))


def grams(ws: list[str]) -> set[tuple[str, ...]]:
    return {tuple(ws[i:i + N]) for i in range(len(ws) - N + 1)}


def test_strings() -> tuple[list[str], int]:
    texts, files = [], 0
    for rel in LOCAL:
        path = ROOT / rel
        if path.exists():
            texts.append(path.read_text(encoding="utf-8", errors="replace"))
            files += 1
    subprocess.run(["git", "-C", str(ROOT), "fetch", "-q", "origin",
                    f"claude/v15-fable-review-app:refs/remotes/{REVIEW_REF}"], check=False,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    listing = subprocess.run(["git", "-C", str(ROOT), "ls-tree", "-r", "--name-only", REVIEW_REF, REVIEW_DIR],
                             capture_output=True, text=True)
    for name in listing.stdout.split():
        shown = subprocess.run(["git", "-C", str(ROOT), "show", f"{REVIEW_REF}:{name}"], capture_output=True, text=True)
        texts.append(shown.stdout)
        files += 1
    strings = []
    for t in texts:
        strings += re.findall(r'"((?:[^"\\\n]|\\.){3,})"', t)
        strings += [line for line in t.splitlines() if len(words(line)) >= 2]  # plain-text lists too
    return strings, files


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("files", nargs="+", type=Path)
    parser.add_argument("--drop", action="store_true")
    args = parser.parse_args()
    strings, files = test_strings()
    exact = {" ".join(words(s)) for s in strings if words(s)}
    tgrams: set[tuple[str, ...]] = set()
    for s in strings:
        tgrams |= grams(words(s))
    print(f"test files read: {files}; test strings: {len(strings)}")
    for path in args.files:
        lines = path.read_text(encoding="utf-8").splitlines()
        hit_exact, hit_gram, keep = [], [], []
        for n, raw in enumerate(lines, 1):
            ws = words(raw.partition("\t")[2])
            if " ".join(ws) in exact:
                hit_exact.append(n)
            elif grams(ws) & tgrams:
                hit_gram.append(n)
            else:
                keep.append(raw)
        print(f"{path.name}: {len(lines)} lines; exact {len(hit_exact)} {hit_exact}; 5-word runs {len(hit_gram)} {hit_gram}")
        if args.drop and (hit_exact or hit_gram):
            path.write_text("\n".join(keep) + "\n", encoding="utf-8")
            print(f"  dropped {len(hit_exact) + len(hit_gram)}")


if __name__ == "__main__":
    sys.exit(main())
