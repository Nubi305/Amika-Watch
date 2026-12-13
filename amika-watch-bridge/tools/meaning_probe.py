"""Can the encoder already inside the app find a memory row that states the same fact in other words?

    python tools/meaning_probe.py                       # the lead's first probe set (tests/data/meaning_set1.json)
    python tools/meaning_probe.py --set FILE            # another set of the same shape
    python tools/meaning_probe.py --json                # the counts as JSON

A set holds groups (one anchor row and rows that state the same fact in other words) and unrelated rows. For each
anchor, every other row is ranked by how close it is, and the tool counts how many of the same-fact rows are in the
nearest 8 and 12. It compares:

  lexical       IDF-weighted stem overlap: what a words-only list can do
  base/mean     BAAI/bge-small-en-v1.5 as the crisis screen pins it, no adapter, the mean of the token vectors
  base/cls      the same, the first token's vector
  merged/mean   the same weights with the shipped crisis adapter merged in: what the phone's file holds today
  recovered     the phone's file as it is (adapter merged, every weight fp16) minus the adapter's low-rank factors
                (fp16): the base encoder got back from what the phone holds plus one small file

The base files are the crisis screen's (tools/get_crisis_screen_model.py). Text in a set is made up (docs/briefs/
phone-meaning.md). Nothing is written.
"""
from __future__ import annotations

import argparse
import json
import math
import re
import sys
import time
from pathlib import Path

import numpy as np
from scipy.special import erf

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from bridge import crisis_model as cm  # noqa: E402

SET1 = ROOT / "tests" / "data" / "meaning_set1.json"
NEAREST = (8, 12)
FLOORS = (0.5, 0.55, 0.6, 0.65, 0.7, 0.75, 0.8, 0.85)
STOP = set("a an the my his her your our their i he she it we they you me him is are was were be been am do does did "
           "to of in on at for with and or but that this as by from about into up out so not no has have had s t".split())


def token_vectors(enc: cm.Encoder, batch: list[list[int]]) -> tuple[np.ndarray, np.ndarray]:
    """Encoder.__call__ without its pooling: every token's vector, and the mask."""
    n, length = len(batch), max(len(ids) for ids in batch)
    ids = np.zeros((n, length), dtype=np.int64)
    mask = np.zeros((n, length), dtype=np.float32)
    for row, seq in enumerate(batch):
        ids[row, :len(seq)] = seq
        mask[row, :len(seq)] = 1.0
    x = enc.word[ids] + enc.pos[:length][None] + enc.type0
    x = cm._layer_norm(x, enc.ln_w, enc.ln_b, enc.eps)
    hidden = x.shape[-1]
    dh = hidden // enc.heads
    bias = ((1.0 - mask) * np.finfo(np.float32).min)[:, None, None, :]
    for layer in enc.layers:
        qkv = cm._dense(x, layer.qkv_w, layer.qkv_b, layer.qkv_lr)
        q, k, v = (qkv[..., j * hidden:(j + 1) * hidden].reshape(n, length, enc.heads, dh).transpose(0, 2, 1, 3)
                   for j in range(3))
        scores = q @ k.transpose(0, 1, 3, 2) / np.sqrt(dh) + bias
        scores = np.exp(scores - scores.max(-1, keepdims=True))
        scores /= scores.sum(-1, keepdims=True)
        att = (scores @ v).transpose(0, 2, 1, 3).reshape(n, length, hidden)
        x = cm._layer_norm(cm._dense(att, layer.out_w, layer.out_b, layer.out_lr) + x, layer.ln1_w, layer.ln1_b, enc.eps)
        h = cm._dense(x, layer.ff1_w, layer.ff1_b, layer.ff1_lr)
        h = 0.5 * h * (1.0 + erf(h / np.sqrt(2.0)))
        x = cm._layer_norm(cm._dense(h, layer.ff2_w, layer.ff2_b, layer.ff2_lr) + x, layer.ln2_w, layer.ln2_b, enc.eps)
    return x, mask


def embed(enc: cm.Encoder, tok: cm.WordPiece, texts: list[str], pool: str = "mean") -> np.ndarray:
    """One unit vector a text."""
    out = []
    for start in range(0, len(texts), 32):
        x, mask = token_vectors(enc, [tok.ids(t) for t in texts[start:start + 32]])
        if pool == "cls":
            v = x[:, 0]
        else:
            m = mask[..., None]
            v = (x * m).sum(1) / m.sum(1)
        out.append(v / np.linalg.norm(v, axis=1, keepdims=True))
    return np.concatenate(out)


def stems(text: str) -> list[str]:
    out = []
    for w in re.findall(r"[a-z0-9]+", text.lower()):
        if w in STOP:
            continue
        for suffix in ("ing", "ed", "es", "s"):
            if len(w) > len(suffix) + 2 and w.endswith(suffix):
                w = w[:-len(suffix)]
                break
        out.append(w)
    return out


def lexical(rows: list[str]) -> np.ndarray:
    """Every row against every row: the shared stems' IDF over the two rows' own."""
    docs = [set(stems(r)) for r in rows]
    df: dict[str, int] = {}
    for d in docs:
        for s in d:
            df[s] = df.get(s, 0) + 1
    idf = {s: math.log(1 + len(rows) / c) for s, c in df.items()}
    own = [sum(idf[s] for s in d) for d in docs]
    scores = np.zeros((len(rows), len(rows)))
    for i, a in enumerate(docs):
        for j, b in enumerate(docs):
            shared = a & b
            if shared and own[i] and own[j]:
                scores[i, j] = sum(idf[s] for s in shared) / math.sqrt(own[i] * own[j])
    return scores


def encoders(folder: Path) -> tuple[cm.WordPiece, dict[str, cm.Encoder], int]:
    """The encoders compared, and the size in bytes of the adapter's low-rank factors as fp16."""
    weights = cm.read_safetensors(folder / "model.safetensors")
    config = json.loads((folder / "config.json").read_text(encoding="utf-8"))
    tok = cm.WordPiece((folder / "vocab.txt").read_text(encoding="utf-8"))
    adapter = dict(np.load(cm.ADAPTER_PATH))
    deltas = cm.lora_deltas(adapter)
    # What the phone's file holds: every weight fp16, the adapter merged in.
    held = {name: ((w.astype(np.float32) + deltas[name]) if name in deltas else w.astype(np.float32))
            .astype(np.float16).astype(np.float32) if w.dtype.kind == "f" else w for name, w in weights.items()}
    # The small file: the adapter's factors as fp16, taken off again at load.
    scale = float(adapter["scale"])
    back, size = {}, 0
    for key in adapter:
        if key.endswith(".A"):
            name = key[:-2]
            a, b = adapter[key].astype(np.float16), adapter[name + ".B"].astype(np.float16)
            size += (a.size + b.size) * 2
            back[name] = -scale * (b.astype(np.float32) @ a.astype(np.float32))
    return tok, {"base": cm.Encoder(weights, config), "merged": cm.Encoder(weights, config, deltas),
                 "recovered": cm.Encoder(held, config, back)}, size


def measure(data: dict, folder: Path) -> dict:
    rows, owner = [], []
    for g, group in enumerate(data["groups"]):
        for text in [group["anchor"], *group["same"]]:
            rows.append(text)
            owner.append(g)
    for text in data["unrelated"]:
        rows.append(text)
        owner.append(-1)
    anchors = [i for i, g in enumerate(owner) if g >= 0 and rows[i] == data["groups"][g]["anchor"]]
    tok, encs, size = encoders(folder)
    scores = {"lexical": lexical(rows)}
    timing = {}
    for name, pool in (("base", "mean"), ("base", "cls"), ("merged", "mean"), ("recovered", "mean")):
        start = time.time()
        vectors = embed(encs[name], tok, rows, pool)
        timing[f"{name}/{pool}"] = round(1000 * (time.time() - start) / len(rows), 1)
        scores[f"{name}/{pool}"] = vectors @ vectors.T
        if name == "base" and pool == "mean":
            base = vectors
        if name == "recovered":
            cosine = (base * vectors).sum(1)
    out: dict = {"groups": len(data["groups"]), "unrelated": len(data["unrelated"]), "rows": len(rows),
                 "factor_bytes_fp16": size, "recovered_vs_base_cosine_min": round(float(cosine.min()), 6),
                 "ms_a_row_numpy": timing, "methods": {}}
    for name, table in scores.items():
        found = {n: 0 for n in NEAREST}
        whole, above, by, floors = 0, [], {}, {}
        for i in anchors:
            s = table[i].astype(np.float64).copy()
            s[i] = -math.inf
            rank = {int(j): r for r, j in enumerate(np.argsort(-s, kind="stable"))}
            same = sorted(rank[j] for j, g in enumerate(owner) if g == owner[i] and j != i)
            for n in NEAREST:
                found[n] += sum(r < n for r in same)
            whole += all(r < NEAREST[0] for r in same)
            above.append(same[-1] - (len(same) - 1))
            cls = by.setdefault(data["groups"][owner[i]].get("class", "-"), [0, 0, 0])
            cls[0] += sum(r < NEAREST[0] for r in same)
            cls[1] += len(same)
            cls[2] += sum(r < NEAREST[1] for r in same)
            if name != "lexical":
                near = np.argsort(-s, kind="stable")[:NEAREST[0]]
                for f in FLOORS:
                    got = floors.setdefault(f, [0, 0])
                    for j in near:
                        if s[j] >= f:
                            got[0 if owner[j] == owner[i] else 1] += 1
        total = sum(len(g["same"]) for g in data["groups"])
        out["methods"][name] = {"same_fact_rows": total, **{f"in_nearest_{n}": found[n] for n in NEAREST},
                                f"groups_whole_in_nearest_{NEAREST[0]}": whole, "anchors": len(anchors),
                                "other_rows_above_the_last_median": int(np.median(above)),
                                "by_class": {c: f"{a}/{b}" for c, (a, b, _) in sorted(by.items())},
                                f"by_class_nearest_{NEAREST[1]}": {c: f"{d}/{b}" for c, (_, b, d) in sorted(by.items())}}
        if floors:
            # "nearest 8 and above a floor": the same-fact rows offered, and the other rows offered an anchor (mean).
            out["methods"][name]["floor_in_nearest_8"] = {
                f"{f:.2f}": {"same_fact": a, "other_rows_an_anchor": round(b / len(anchors), 2)}
                for f, (a, b) in sorted(floors.items())}
    return out


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--set", type=Path, default=SET1)
    ap.add_argument("--base", type=Path, default=None, help="the models folder (default: the Bridge's)")
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--classes-12", action="store_true", help="also the classes in the nearest 12")
    ap.add_argument("--floors", action="store_true",
                    help="also 'nearest 8 and above a floor': same-fact rows offered, + other rows an anchor")
    args = ap.parse_args()
    folder = cm.base_dir(args.base)
    if not (folder / "model.safetensors").is_file():
        print(f"not measured: the base files are not in {folder} (tools/get_crisis_screen_model.py)")
        return 2
    result = measure(json.loads(args.set.read_text(encoding="utf-8")), folder)
    if args.json:
        print(json.dumps(result, indent=1))
        return 0
    print(f"{result['groups']} groups, {result['unrelated']} unrelated rows, {result['rows']} rows in all")
    print(f"the adapter's low-rank factors as fp16: {result['factor_bytes_fp16']} bytes; "
          f"recovered against base, lowest cosine of a row: {result['recovered_vs_base_cosine_min']}")
    print("ms a row (numpy, this machine): " + ", ".join(f"{k} {v}" for k, v in result["ms_a_row_numpy"].items()))
    for name, m in result["methods"].items():
        print(f"{name:13} in the nearest 8: {m['in_nearest_8']}/{m['same_fact_rows']}  nearest 12: "
              f"{m['in_nearest_12']}/{m['same_fact_rows']}  groups whole in 8: {m['groups_whole_in_nearest_8']}/"
              f"{m['anchors']}  other rows above the last (median): {m['other_rows_above_the_last_median']}")
        print("              " + "  ".join(f"{c} {v}" for c, v in m["by_class"].items()))
        if args.classes_12:
            print("     in 12:   " + "  ".join(f"{c} {v}" for c, v in m["by_class_nearest_12"].items()))
        if args.floors and "floor_in_nearest_8" in m:
            print("     floor:   " + "  ".join(f"{f} {v['same_fact']}/{m['same_fact_rows']} +{v['other_rows_an_anchor']}"
                                         for f, v in m["floor_in_nearest_8"].items()))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
