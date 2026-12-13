"""phone-meaning round 2, item 3: the ceiling, and "meaning or forms".

For each anchor of a meaning set (tests/data/meaning_set2.json, meaning_set3.json), every other row is ranked as
tools/meaning_probe.py ranks it, by:
- meaning: the recovered encoder's cosine (the phone's path);
- forms: (alone, ties in row order) memory-see's value forms (amika_brain/forms.py at its branch's sha, read with `git show`, not copied here):
  a row shares a value with the anchor when any reading of a number, time, date or closed-table token (`n:`, `t:`,
  `d:`, `x:`; a unit alone `u:` does not count) is the same;
- meaning or forms: the better of the two, a shared form counting as closeness 1 (rows that share a value first, then
  by meaning), ties by the meaning cosine.
Reported: same-fact rows in the nearest 8 and 12, by class, and set 3's no_shared_word groups by kind (hit or miss
per row, no lines printed). Usage: python tools/meaning_forms.py [--forms-sha bdeca62b] [--base DIR]
"""
from __future__ import annotations

import argparse
import json
import math
import subprocess
import sys
import types
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
from bridge import crisis_model as cm  # noqa: E402
from meaning_probe import embed, encoders  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
DATA = Path(__file__).resolve().parents[1] / "tests/data"
# Set 3's no_shared_word groups, in file order, by the kind the writer was asked for (labelled by phone-meaning from
# the kinds list; the lines themselves were not changed).
SET3_KINDS = ["named day for a date", "named day for a date", "initials for a name", "team nickname",
              "unit conversion", "unit conversion", "number in words or pairs", "number in words or pairs",
              "code with its space moved", "code with its space moved", "time in words", "money in words"]


def load_forms(sha: str) -> types.ModuleType:
    text = subprocess.run(["git", "show", f"{sha}:amika-brain/amika_brain/forms.py"], cwd=ROOT, capture_output=True,
                          text=True, check=True).stdout
    module = types.ModuleType("memory_see_forms")
    exec(compile(text, f"{sha}:forms.py", "exec"), module.__dict__)  # nosec B102: this repo's own file at a pinned sha
    return module


def value_keys(forms_module: types.ModuleType, text: str) -> set[str]:
    keys = set()
    for token in forms_module.forms(text):
        if token.startswith("u:"):
            continue
        for reading in forms_module.readings(token):
            keys.add(reading)
    return keys


def ranks(scores: np.ndarray, i: int, tie: np.ndarray | None) -> dict[int, int]:
    s = scores.astype(np.float64).copy()
    s[i] = -math.inf
    # by score, then by the meaning cosine (forms alone: by row order, its stable sort)
    order = np.lexsort((-tie, -s)) if tie is not None else np.argsort(-s, kind="stable")
    return {int(j): r for r, j in enumerate(order)}


def measure(data: dict, tok, enc, forms_module, kinds: list[str] | None) -> dict:
    rows, owner = [], []
    for g, group in enumerate(data["groups"]):
        for text in [group["anchor"], *group["same"]]:
            rows.append(text)
            owner.append(g)
    rows += data["unrelated"]
    owner += [-1] * len(data["unrelated"])
    anchors = [i for i, g in enumerate(owner) if g >= 0 and rows[i] == data["groups"][g]["anchor"]]
    v = embed(enc, tok, rows)
    meaning = v @ v.T
    keys = [value_keys(forms_module, t) for t in rows]
    out: dict = {}
    for name in ("meaning", "forms", "meaning or forms"):
        found8 = found12 = 0
        by: dict[str, list[int]] = {}
        shared_rows = []
        per_kind: dict[str, list[str]] = {}
        nsw = 0
        for i in anchors:
            share = np.array([1.0 if keys[i] & keys[j] else 0.0 for j in range(len(rows))])
            score = {"meaning": meaning[i], "forms": share, "meaning or forms": np.maximum(meaning[i], share)}[name]
            r = ranks(score, i, None if name == "forms" else meaning[i])
            shared_rows.append(int(share.sum() - share[i]))
            same = [j for j, g in enumerate(owner) if g == owner[i] and j != i]
            hit8 = [r[j] < 8 for j in same]
            found8 += sum(hit8)
            found12 += sum(r[j] < 12 for j in same)
            cls = data["groups"][owner[i]]["class"]
            c = by.setdefault(cls, [0, 0, 0])
            c[0] += sum(hit8)
            c[1] += sum(r[j] < 12 for j in same)
            c[2] += len(same)
            if kinds and cls == "no_shared_word":
                per_kind.setdefault(kinds[nsw], []).extend("hit" if h else "miss" for h in hit8)
                nsw += 1
        out[name] = {"in_nearest_8": found8, "in_nearest_12": found12, "of": sum(len(g["same"]) for g in data["groups"]),
                     "by_class_8_12": {k: f"{a}/{b} of {n}" for k, (a, b, n) in sorted(by.items())},
                     "rows_sharing_a_value_with_an_anchor_median": float(np.median(shared_rows))}
        if per_kind:
            out[name]["no_shared_word_by_kind_in_8"] = {k: f"{v.count('hit')} of {len(v)}" for k, v in per_kind.items()}
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--forms-sha", default="bdeca62b")
    ap.add_argument("--base", type=Path, default=None)
    args = ap.parse_args()
    folder = cm.base_dir(args.base)
    if not (folder / "model.safetensors").is_file():
        print(f"not measured: the base files are not in {folder}")
        return 0
    forms_module = load_forms(args.forms_sha)
    tok, encs, _ = encoders(folder)
    result = {"forms_sha": args.forms_sha}
    for set_name, kinds in (("meaning_set2", None), ("meaning_set3", SET3_KINDS)):
        data = json.loads((DATA / f"{set_name}.json").read_text(encoding="utf-8"))
        result[set_name] = measure(data, tok, encs["recovered"], forms_module, kinds)
    print(json.dumps(result, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
