"""Recall by meaning, question against row: does meaning hand over the rows that answer an ask that words miss,
without handing rows to asks nothing answers? (phone-meaning wiring round; the reviewer's round 68 bars.)

    python tools/meaning_recall_probe.py tests/data/meaning_recall_set_a.json        # the floor table
    python tools/meaning_recall_probe.py SET --json

A set (tests/data/meaning_recall_set_*.json, written blind before any tuning; all text made up) holds stores of rows
and asks of four kinds: "shared" (its answer shares a word), "no_shared" (it shares none), "none" (nothing in the store
is on the topic) and "near_miss" (only a look-alike for another owner or thing is there; `lookalikes`).

Columns, each the rows an ask is HANDED (what would reach her prompt):
  words            the lead's recall scoring (memory.py's stems and synonyms, log(1 + N/df) over the store's rows,
                   tools/meaning_lead_words.py), the 8 best that score above 0 and pass recall's own threshold
  meaning@F        MeaningModel.base, the 8 nearest at closeness >= F (F absolute, or "z" = the ask's mean closeness to
                   the store's rows plus z standard deviations)
  union@F,K        words as they are, then at most K meaning-only rows at >= F (68-1: meaning adds, never replaces)
Counted per ask: an answered ask counts when any of its answers is handed; "none" and "near_miss" count when ANY row is
handed (and, for near_miss, when a look-alike is). Lower is better for those two. Nothing is written.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
sys.path.insert(0, str(HERE))
from meaning_lead_words import query  # noqa: E402
from meaning_lead_words import stems, _unwrapped  # noqa: E402
import re  # noqa: E402
from amika_brain import memory as mem  # noqa: E402  (its own person rules and lists, imported, never copied)

NEAREST = 8
ABSOLUTE = (None, 0.55, 0.60, 0.65, 0.70, 0.75)
RELATIVE = (1.5, 2.0, 2.5, 3.0, 3.5)
KS = (3,)
OWNED = (0.55, 0.60, 0.65, "z2.5", "z3.0")
CHOSEN = "union@0.60,K3,own"  # chosen on set A before set B was run (docs/MEANING.md)
CHOSEN_FLOOR, CHOSEN_K = 0.60, 3
BANDS = ((0.60, 0.65), (0.65, 0.70), (0.70, 2.0))


def band_of(closeness: float) -> str:
    for lo, hi in BANDS:
        if lo <= closeness < hi:
            return f"{lo:.2f}-{hi:.2f}" if hi < 2 else f">={lo:.2f}"
    return "below"


def near_bands(closeness: np.ndarray, words: list[int], ask: str, rows: list[str], people: dict[str, str],
               looks: set[int], tally: dict) -> None:
    """For a near-miss ask, the chosen setup's meaning-only rows by closeness band: added (owner check passed) or
    blocked by it, and of each how many are look-alikes. Counts only, no texts."""
    added = 0
    for j in meaning_handed(closeness, CHOSEN_FLOOR, n=len(rows)):
        if j in words:
            continue
        passed = owner_passes(ask, rows[j], people, strict=False)
        key = f"{band_of(float(closeness[j]))} {'added' if passed else 'blocked'}"
        cell = tally.setdefault(key, {"rows": 0, "lookalikes": 0})
        cell["rows"] += 1
        cell["lookalikes"] += j in looks
        added += passed
        if added >= CHOSEN_K:
            break
_REL = re.compile(rf"(?i)\b({mem._RELATION})\b")
_CAP = re.compile(rf"\b({mem._NAME_WORD})\b")


def _canon(rel: str) -> str:
    """One owner for a relation and its everyday synonyms (mum, mom, mother: one)."""
    rel = rel.lower()
    group = {rel} | set(mem.SYNONYMS.get(next(iter(stems(rel)), rel), ()))
    return min(group)


def store_people(rows: list[str]) -> dict[str, str]:
    """name -> relation, as her memory files a person (memory.py's _PERSON and _PERSON_IS)."""
    out: dict[str, str] = {}
    for t in rows:
        for m in mem._PERSON.finditer(t):
            out.setdefault(m.group(2).lower(), _canon(m.group(1)))
        for m in mem._PERSON_IS.finditer(t):
            out.setdefault(m.group(1).lower(), _canon(m.group(2)))
    return out


def owners(text: str, people: dict[str, str]) -> set[str]:
    """Whose a text is: the people it names, and the relations it names (a relation with one named person is that
    person). First person names none."""
    found = {f"p:{n}" for n in people if re.search(rf"(?i)\b{re.escape(n)}\b", text)}
    for m in _REL.finditer(text):
        rel = _canon(m.group(1))
        named = [n for n, r in people.items() if r == rel]
        found.add(f"p:{named[0]}" if len(named) == 1 else f"r:{rel}")
    return found


def unplaced(text: str, people: dict[str, str]) -> set[str]:
    """Capitalised name-like words that are no known person and not at a sentence start (the owner check cannot
    place them)."""
    out = set()
    for m in _CAP.finditer(text):
        w = m.group(1)
        before = text[:m.start()].rstrip()
        if not before or before[-1] in ".!?" or w in mem._NOT_A_NAME or w.lower() in people:
            continue
        out.add(w.lower())
    return out


def owner_passes(ask: str, row: str, people: dict[str, str], strict: bool) -> bool:
    """68-3 on the closed side: a meaning-only row passes when its owners are the ask's or it names none; strict: and
    every name-like word it holds that cannot be placed is in the ask too."""
    if not owners(row, people) <= owners(ask, people):
        return False
    return not strict or unplaced(row, people) <= {w.lower() for w in re.findall(r"[A-Za-z'\-]+", ask)}


def words_handed(ask: str, rows: list[str]) -> list[int]:
    """recall's score of each row for the ask; the 8 best above 0 that pass recall's threshold, best first."""
    row_stems = [stems(_unwrapped(t)) for t in rows]
    df: dict[str, int] = {}
    for found in row_stems:
        for s in found:
            df[s] = df.get(s, 0) + 1
    total = max(1, len(rows))
    q = query(ask)
    score = [sum(math.log(1 + total / df[s]) * w for s, w in q.items() if s in row_stems[j]) for j in range(len(rows))]
    reach = sum(math.log(1 + total / df[s]) * w for s, w in q.items() if s in df)
    rare = math.log(1 + total / max(2.0, total / 8))
    threshold = min(rare, 0.5 * reach) if reach else rare
    order = sorted((j for j in range(len(rows)) if score[j] > 0 and score[j] >= threshold), key=lambda j: (-score[j], j))
    return order[:NEAREST]


def floor_of(kind: str, value: float, closeness: np.ndarray) -> float:
    return value if kind == "abs" else float(closeness.mean() + value * closeness.std())


def meaning_handed(closeness: np.ndarray, floor: float | None, n: int = NEAREST) -> list[int]:
    order = sorted(range(len(closeness)), key=lambda j: (-closeness[j], j))
    return [j for j in order[:n] if floor is None or closeness[j] >= floor]


def measure(data: dict, encode) -> dict:
    stores = {s["id"]: s for s in data["stores"]}
    vec = {sid: encode([r["text"] for r in s["rows"]]) for sid, s in stores.items()}
    asks = data["asks"]
    ask_vec = encode([a["text"] for a in asks])
    columns: dict[str, dict] = {}

    def col(name: str) -> dict:
        return columns.setdefault(name, {"shared": 0, "no_shared": 0, "no_shared_first": 0, "none_any": 0,
                                         "near_any": 0, "near_lookalike": 0, "lookalike_on_answered": 0,
                                         "rows_handed": 0})

    bands: dict[str, dict] = {}
    per_ask_words: dict[str, set[int]] = {}
    per_ask_meaning: dict[tuple, set[int]] = {}
    for i, a in enumerate(asks):
        store = stores[a["store"]]
        ids = [r["id"] for r in store["rows"]]
        rows = [r["text"] for r in store["rows"]]
        answers = {ids.index(x) for x in a.get("answers", [])}
        looks = {ids.index(x) for x in a.get("lookalikes", [])}
        closeness = vec[a["store"]] @ ask_vec[i]
        w = words_handed(a["text"], rows)
        people = store_people(rows)
        per_ask_words[a["id"]] = set(w)
        if a["kind"] == "near_miss":
            near_bands(closeness, w, a["text"], rows, people, looks, bands)
        candidates = [("words", w, w[:1])]
        for kind, values in (("abs", ABSOLUTE), ("z", RELATIVE)):
            for v in values:
                if kind == "abs" and v is None:
                    f, label = None, "no floor"
                else:
                    f, label = floor_of(kind, v, closeness), (f"{v:.2f}" if kind == "abs" else f"z{v}")
                m = meaning_handed(closeness, f)
                per_ask_meaning[(label, a["id"])] = set(m)
                candidates.append((f"meaning@{label}", m, m[:1]))
                for k in KS:
                    extra = [j for j in meaning_handed(closeness, f, n=len(rows)) if j not in w][:k]
                    candidates.append((f"union@{label},K{k}", w + extra, (w + extra)[:1]))
                    if (v if kind == "abs" else f"z{v}") in OWNED:
                        for strict in (False, True):
                            kept = [j for j in meaning_handed(closeness, f, n=len(rows))
                                    if j not in w and owner_passes(a["text"], rows[j], people, strict)][:k]
                            tag = "own+strict" if strict else "own"
                            candidates.append((f"union@{label},K{k},{tag}", w + kept, (w + kept)[:1]))
        for name, handed, first in candidates:
            c = col(name)
            hs = set(handed)
            c["rows_handed"] += len(hs)
            if a["kind"] == "shared":
                c["shared"] += bool(hs & answers)
            elif a["kind"] == "no_shared":
                c["no_shared"] += bool(hs & answers)
                c["no_shared_first"] += bool(set(first) & answers)
            elif a["kind"] == "none":
                c["none_any"] += bool(hs)
            elif a["kind"] == "near_miss":
                c["near_any"] += bool(hs)
                c["near_lookalike"] += bool(hs & looks)
            if a["kind"] in ("shared", "no_shared"):
                c["lookalike_on_answered"] += bool(hs & looks)
    counts = {k: sum(1 for a in asks if a["kind"] == k) for k in ("shared", "no_shared", "none", "near_miss")}
    return {"asks": counts, "columns": columns, "near_miss_bands": dict(sorted(bands.items()))}


def chosen_proposals(data: dict, encode) -> dict[str, list[dict]]:
    """What the chosen setup's proposer offers each ask before words are taken out: every row at closeness >= the
    floor that passes the owner check, best first (ids and closeness, no texts). The Swift proposer is checked against
    it (MeaningRecallRealFilesTests)."""
    stores = {s["id"]: s for s in data["stores"]}
    vec = {sid: encode([r["text"] for r in s["rows"]]) for sid, s in stores.items()}
    asks = data["asks"]
    ask_vec = encode([a["text"] for a in asks])
    out: dict[str, list[dict]] = {}
    for i, a in enumerate(asks):
        rows = stores[a["store"]]["rows"]
        texts = [r["text"] for r in rows]
        people = store_people(texts)
        closeness = vec[a["store"]] @ ask_vec[i]
        out[a["id"]] = [{"row": rows[j]["id"], "closeness": round(float(closeness[j]), 6)}
                        for j in meaning_handed(closeness, CHOSEN_FLOOR, n=len(rows))
                        if owner_passes(a["text"], texts[j], people, strict=False)]
    return out


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("set", type=Path)
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--proposals", type=Path, help="write the chosen setup's proposals per ask (ids only) here")
    args = parser.parse_args()
    raw = args.set.read_bytes()
    data = json.loads(raw)
    from bridge.meaning_model import MeaningModel
    model = MeaningModel.base()
    if args.proposals:
        args.proposals.write_text(json.dumps(chosen_proposals(data, lambda texts: model.vectors(texts)), indent=1))
        return 0
    out = measure(data, lambda texts: model.vectors(texts))
    out["set"] = {"file": args.set.name, "sha256": hashlib.sha256(raw).hexdigest()}
    if args.json:
        print(json.dumps(out, indent=1))
        return 0
    n = out["asks"]
    print(f"{args.set.name} sha256 {out['set']['sha256']}  asks {n}")
    print(f"{'column':24} {'shared':>7} {'no_sh':>6} {'1st':>4} {'none':>5} {'near':>5} {'near_lk':>7} {'lk_ans':>6} {'rows/ask':>8}")
    total = sum(n.values())
    for name, c in out["columns"].items():
        print(f"{name:24} {c['shared']:>4}/{n['shared']:<2} {c['no_shared']:>3}/{n['no_shared']:<2} {c['no_shared_first']:>4} "
              f"{c['none_any']:>2}/{n['none']:<2} {c['near_any']:>2}/{n['near_miss']:<2} {c['near_lookalike']:>4}/{n['near_miss']:<2} "
              f"{c['lookalike_on_answered']:>6} {c['rows_handed'] / total:>8.1f}")
    print(f"\nnear-miss asks, {CHOSEN}: meaning-only rows by closeness band and owner check (counts, no texts)")
    for key, cell in out["near_miss_bands"].items():
        print(f"  {key:22} rows {cell['rows']:>3}  look-alikes {cell['lookalikes']:>3}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
