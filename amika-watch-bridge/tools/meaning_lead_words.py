"""The lead's column for a meaning set: how today's word ranking (her recall's, amika_brain/memory.py) does on it.

For each anchor of a set (tests/data/meaning_set2.json, meaning_set3.json), every other row is scored as `recall`
scores a fact for a message: the anchor's stems at weight 1 and their everyday synonyms at 0.6 (`Memory._query`,
with no people in the memory), each shared stem worth log(1 + N / df) over the set's rows (`recall`'s score; N and df
counted over every row but the anchor, as her facts are). Rows are ranked by that score, ties by row order (the file's
order, the same tie the meaning column uses when two cosines are equal); a row scoring 0 shares no word and never ranks
above one that shares any.

Reported: same-fact rows in the nearest 8 and 12, by class, set 3's no_shared_word groups by kind, and how many of
those same-fact rows also pass recall's own threshold (what she would actually be handed). memory.py's functions are
imported, not copied: this is the lead's ranking as it is today. Usage: python tools/meaning_lead_words.py
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = Path(__file__).resolve().parents[1] / "tests/data"
sys.path.insert(0, str(ROOT / "amika-brain"))
sys.path.insert(0, str(Path(__file__).resolve().parent))
from amika_brain.memory import SYNONYMS, _unwrapped, stems  # noqa: E402
from meaning_forms import SET3_KINDS  # noqa: E402


def query(message: str) -> dict[str, float]:
    """Memory._query with no people: his words, then their synonyms at 0.6."""
    asked = stems(message)
    out = {s: 1.0 for s in asked}
    for s in asked:
        for other in SYNONYMS.get(s, ()):
            out.setdefault(other, 0.6)
    return out


def scores(rows: list[str], i: int) -> tuple[list[float], float]:
    """recall's score of every row for row i as the message (row i itself -inf), and recall's threshold."""
    row_stems = [stems(_unwrapped(t)) for t in rows]
    df: dict[str, int] = {}
    for j, found in enumerate(row_stems):
        if j == i:
            continue
        for s in found:
            df[s] = df.get(s, 0) + 1
    total = max(1, len(rows) - 1)
    q = query(rows[i])
    out = [-math.inf if j == i else sum(math.log(1 + total / df[s]) * w for s, w in q.items() if s in row_stems[j])
           for j in range(len(rows))]
    reach = sum(math.log(1 + total / df[s]) * w for s, w in q.items() if s in df)
    floor = math.log(1 + total / max(2.0, total / 8))
    return out, (min(floor, 0.5 * reach) if reach else floor)


def measure(data: dict, kinds: list[str] | None) -> dict:
    rows, owner = [], []
    for g, group in enumerate(data["groups"]):
        for text in [group["anchor"], *group["same"]]:
            rows.append(text)
            owner.append(g)
    rows += data["unrelated"]
    owner += [-1] * len(data["unrelated"])
    anchors = [i for i, g in enumerate(owner) if g >= 0 and rows[i] == data["groups"][g]["anchor"]]
    found8 = found12 = passed = 0
    by: dict[str, list[int]] = {}
    per_kind: dict[str, list[str]] = {}
    nsw = 0
    for i in anchors:
        s, threshold = scores(rows, i)
        order = sorted(range(len(rows)), key=lambda j: (-s[j], j))
        rank = {j: r for r, j in enumerate(order)}
        same = [j for j, g in enumerate(owner) if g == owner[i] and j != i]
        hit8 = [rank[j] < 8 and s[j] > 0 for j in same]
        hit12 = [rank[j] < 12 and s[j] > 0 for j in same]
        found8 += sum(hit8)
        found12 += sum(hit12)
        passed += sum(s[j] > 0 and s[j] >= threshold for j in same)
        cls = data["groups"][owner[i]]["class"]
        c = by.setdefault(cls, [0, 0, 0])
        c[0] += sum(hit8)
        c[1] += sum(hit12)
        c[2] += len(same)
        if kinds and cls == "no_shared_word":
            per_kind.setdefault(kinds[nsw], []).extend("hit" if h else "miss" for h in hit8)
            nsw += 1
    out = {"in_nearest_8": found8, "in_nearest_12": found12, "of": sum(len(g["same"]) for g in data["groups"]),
           "pass_recalls_threshold": passed,
           "by_class_8_12": {k: f"{a}/{b} of {n}" for k, (a, b, n) in sorted(by.items())}}
    if per_kind:
        out["no_shared_word_by_kind_in_8"] = {k: f"{v.count('hit')} of {len(v)}" for k, v in per_kind.items()}
    return out


def main() -> int:
    result = {}
    for set_name, kinds in (("meaning_set2", None), ("meaning_set3", SET3_KINDS)):
        data = json.loads((DATA / f"{set_name}.json").read_text(encoding="utf-8"))
        result[set_name] = measure(data, kinds)
    print(json.dumps(result, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
