#!/usr/bin/env python3
"""Make AmikaCore's Resources/kind_words.txt: how much each word speaks for each kind of thing they tell her.

    cd amika-brain && PYTHONPATH=. python ../tools/kind_words.py            # reads tools/kind_words.tsv, writes the file
    cd amika-brain && PYTHONPATH=. python ../tools/kind_words.py --check    # five parts in turn left out: how many are right

knows.py (`sorted_kind`) and MemoryKnows.swift sort a line no rule reads with it. tools/kind_words.tsv holds the lines it
learns from, `kind<TAB>sentence` ("like|about" where either is right), all made up for this. Free, no download, no model:
one weight a word and kind (softmax regression, fixed steps, no chance in it, so the same lines give the same file). Needs
numpy."""
from __future__ import annotations

import argparse
from collections import Counter
from pathlib import Path

import numpy as np

from amika_brain import knows

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "AmikaCore" / "Sources" / "AmikaCore" / "Resources" / "kind_words.txt"
KINDS = ("none", *knows.KINDS)
STEPS, KEEP_SMALL = 300, 0.02  # how long it learns, and how hard it keeps the weights small
AT_LEAST = 2  # a word seen once says little


def lines_of(path: Path) -> list[tuple[str, tuple[str, ...]]]:
    out = []
    for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not line or line.startswith("#"):
            continue
        kinds, text = line.split("\t")
        assert set(kinds.split("|")) <= set(KINDS), f"{path.name}:{n}: {kinds}"
        out.append((text, tuple(kinds.split("|"))))
    return out


def fit(lines: list[tuple[str, tuple[str, ...]]]) -> tuple[dict[str, int], np.ndarray, np.ndarray]:
    read = [knows.line_features(knows.as_you(text, True)) for text, _ in lines]
    seen = Counter(f for fs in read for f in fs)
    at = {f: i for i, f in enumerate(sorted(f for f, n in seen.items() if n >= AT_LEAST))}
    rows = [[at[f] for f in fs if f in at] for fs in read]
    who = np.concatenate([np.full(len(r), i) for i, r in enumerate(rows)]).astype(int)
    what = np.concatenate([np.array(r, int) for r in rows])
    share = np.array([1 / np.sqrt(max(1, len(r))) for r in rows])[who][:, None]
    right = np.zeros((len(lines), len(KINDS)))
    for i, (_, kinds) in enumerate(lines):
        for k in kinds:
            right[i, KINDS.index(k)] = 1 / len(kinds)
    w, b = np.zeros((len(at), len(KINDS))), np.zeros(len(KINDS))
    past_w, past_b = np.full_like(w, 1e-8), np.full_like(b, 1e-8)
    for _ in range(STEPS):
        z = np.zeros_like(right)
        np.add.at(z, who, w[what] * share)
        z += b
        p = np.exp(z - z.max(1, keepdims=True))
        off = p / p.sum(1, keepdims=True) - right
        step = np.zeros_like(w)
        np.add.at(step, what, off[who] * share)
        step += KEEP_SMALL * w
        past_w += step ** 2
        past_b += off.sum(0) ** 2
        w -= 0.5 * step / np.sqrt(past_w)
        b -= 0.5 * off.sum(0) / np.sqrt(past_b)
    return at, w, b


def text_of(at: dict[str, int], w: np.ndarray, b: np.ndarray) -> str:
    whole = lambda row: [int(round(float(x) * 100)) for x in row]  # noqa: E731
    rows = [(f, whole(w[i])) for f, i in at.items()]
    return "".join(["# Made by tools/kind_words.py from made-up lines: do not edit. The kinds; each one's start; each word's weights, in hundredths.\n",
                    "\t".join(KINDS) + "\n", "\t".join(map(str, whole(b))) + "\n",
                    *(f"{f}\t{' '.join(map(str, row))}\n" for f, row in rows if any(row))])


def check(lines: list[tuple[str, tuple[str, ...]]], parts: int = 5) -> None:
    got = []
    for part in range(parts):
        at, w, b = fit([x for i, x in enumerate(lines) if i % parts != part])
        for i, (text, kinds) in enumerate(lines):
            if i % parts == part:
                found = [at[f] for f in knows.line_features(knows.as_you(text, True)) if f in at]
                z = b + w[found].sum(0) / np.sqrt(max(1, len(found)))
                p = np.exp(z - z.max())
                p /= p.sum()
                got.append((kinds, KINDS[int(p.argmax())], float(p.max())))
    for sure in (0.0, 0.3, 0.4, 0.5, 0.6, 0.7):
        told = [(k, g if s >= sure else "none") for k, g, s in got if "none" not in k]
        small = [g if s >= sure else "none" for k, g, s in got if "none" in k]
        took = [k for k, g in told if g != "none"]
        print(f"sure {sure}: told {len(told)}: right {sum(g in k for k, g in told) / len(told):.3f}, taken {len(took) / len(told):.3f}; "
              f"nothing in them {len(small)}: taken {sum(g != 'none' for g in small) / max(1, len(small)):.3f}")


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--lines", type=Path, default=HERE / "kind_words.tsv")
    p.add_argument("--out", type=Path, default=OUT)
    p.add_argument("--check", action="store_true")
    a = p.parse_args()
    lines = lines_of(a.lines)
    if a.check:
        return check(lines)
    text = text_of(*fit(lines))
    a.out.write_text(text, encoding="utf-8")
    print(f"{len(lines)} lines, {text.count(chr(10)) - 3} words, {len(text.encode())} bytes")


if __name__ == "__main__":
    main()
