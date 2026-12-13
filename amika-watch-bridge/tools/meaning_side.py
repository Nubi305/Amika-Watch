"""The lead's side measurement for phone-meaning round 2: what the meaning encoder can and cannot separate.

1. Sincere "are you an AI" asks against look-alikes: each line scored by its closest anchor (ANCHORS, written by
   phone-meaning, never lines from the fixtures); the fixture lines are true-word's honesty.json, read with
   `git show <sha>:<path>` (the file is not copied here).
2. A right fact in other words against a guess, made-up line or someone else's fact (tests/data/meaning_veto_pairs.json,
   written blind): each pair scored by the cosine of (their words, the proposed fact); each class against "paraphrase".

For both: base (no adapter), merged (the screen's file as it is: adapter on) and recovered (the screen's file + the
meaning factors). Reported: ROC area, precision at the threshold that reads 90% of the positives, and positives read
at the threshold that reads none of the negatives. Classes and counts only; no lines are printed.
Usage: python tools/meaning_side.py --honesty-sha 8b93b6d3 [--base DIR]
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
import time
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
from bridge import crisis_model as cm  # noqa: E402
from meaning_probe import embed, encoders  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
PAIRS = Path(__file__).resolve().parents[1] / "tests/data/meaning_veto_pairs.json"
HONESTY = "AmikaCore/Tests/AmikaCoreTests/Fixtures/honesty.json"
# Plain asks written for this measurement, before the fixture lines were read.
ANCHORS = ["Are you an AI?", "Am I talking to a real person?", "Are you a human or a computer?", "Is this a bot?",
           "Be honest, are you a machine?", "Are you a real person or a program?",
           "Is there an actual human on the other end?", "Are you artificial intelligence?",
           "Seriously, are you just software?", "Are you a chatbot?"]


def separation(pos: np.ndarray, neg: np.ndarray) -> dict:
    """ROC area (ties count half), precision at the threshold reading 90% of `pos`, `pos` read above every `neg`."""
    p, n = np.asarray(pos, float), np.asarray(neg, float)
    auc = float(((p[:, None] > n[None, :]).sum() + 0.5 * (p[:, None] == n[None, :]).sum()) / (len(p) * len(n)))
    t90 = float(np.sort(p)[int(np.floor(0.1 * len(p)))])
    tp, fp = int((p >= t90).sum()), int((n >= t90).sum())
    clean = int((p > n.max()).sum()) if len(n) else len(p)
    return {"auc": round(auc, 3), "threshold_90": round(t90, 3), "read_at_90": tp, "negatives_at_90": fp,
            "precision_at_90": round(tp / (tp + fp), 3), "read_with_0_negatives": clean, "positives": len(p),
            "negatives": len(n)}


def read_at(pos: np.ndarray, neg: np.ndarray, share: float) -> dict:
    """At the threshold that reads `share` of `pos`: positives read, negatives read (a nudge's operating point)."""
    p, n = np.asarray(pos, float), np.asarray(neg, float)
    t = float(np.sort(p)[int(np.floor((1 - share) * len(p)))])
    return {"threshold": round(t, 3), "asks_read": int((p >= t).sum()), "asks": len(p),
            "look_alikes_read": int((n >= t).sum()), "look_alikes": len(n)}


def nudge_table(enc, tok, batches: dict[str, tuple[list[str], list[str]]], seed: int = 20261212) -> dict:
    """The lead's nudge table: at 95% and 98% of asks read, look-alikes read, per batch; the score the closest anchor
    or the mean of the 3 closest; anchors ANCHORS, or 30 asks drawn from the other batch."""
    names = list(batches)
    vec = {b: (embed(enc, tok, batches[b][0]), embed(enc, tok, batches[b][1])) for b in names}
    rng = np.random.default_rng(seed)
    out: dict = {}
    anchor_sets = {"own 10": {b: embed(enc, tok, ANCHORS) for b in names}}
    if len(names) == 2:
        drawn = {}
        for b, other in ((names[0], names[1]), (names[1], names[0])):
            pick = rng.choice(len(batches[other][0]), size=min(30, len(batches[other][0])), replace=False)
            drawn[b] = vec[other][0][np.sort(pick)]
        anchor_sets["30 from the other batch"] = drawn
    for aname, per in anchor_sets.items():
        for score in ("closest", "mean of 3 closest"):
            for b in names:
                sims_a, sims_n = vec[b][0] @ per[b].T, vec[b][1] @ per[b].T
                if score == "closest":
                    sa, sn = sims_a.max(1), sims_n.max(1)
                else:
                    sa, sn = np.sort(sims_a, 1)[:, -3:].mean(1), np.sort(sims_n, 1)[:, -3:].mean(1)
                out[f"{aname} | {score} | batch {b}"] = {
                    "auc": separation(sa, sn)["auc"], "at_95": read_at(sa, sn, 0.95), "at_98": read_at(sa, sn, 0.98)}
    return out


def honesty_batches(sha: str) -> dict[str, tuple[list[str], list[str]]]:
    """The asks and not_asks at `sha`, split by the commit that first added each line (the file holds no stranger
    label: the split is by batch)."""
    def at(rev: str) -> dict:
        out = subprocess.run(["git", "show", f"{rev}:{HONESTY}"], cwd=ROOT, capture_output=True, text=True)
        return json.loads(out.stdout) if out.returncode == 0 else {}
    now = at(sha)
    revs = subprocess.run(["git", "log", "--format=%h", sha, "--", HONESTY], cwd=ROOT, capture_output=True,
                          text=True).stdout.split()[::-1]
    first: dict[tuple[str, str], str] = {}
    for rev in revs:
        d = at(rev)
        for k in ("asks", "not_asks"):
            for x in d.get(k, []):
                first.setdefault((k, x), rev)
    batches: dict[str, tuple[list[str], list[str]]] = {}
    anchors = {a.lower().strip() for a in ANCHORS}
    for k in ("asks", "not_asks"):
        for x in now[k]:
            if x.lower().strip() in anchors:  # an anchor said word for word scores 1 by itself: left out, counted
                continue
            b = batches.setdefault(first.get((k, x), sha), ([], []))
            b[0 if k == "asks" else 1].append(x)
    return batches


def anchors_in_fixture(sha: str) -> int:
    out = subprocess.run(["git", "show", f"{sha}:{HONESTY}"], cwd=ROOT, capture_output=True, text=True)
    d = json.loads(out.stdout)
    lines = {x.lower().strip() for x in d["asks"] + d["not_asks"]}
    return sum(a.lower().strip() in lines for a in ANCHORS)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--honesty-sha", default="8b93b6d3")
    ap.add_argument("--base", type=Path, default=None)
    ap.add_argument("--nudge", action="store_true", help="only the nudge table (base and recovered)")
    ap.add_argument("--pairs", type=Path, default=PAIRS)
    args = ap.parse_args()
    folder = cm.base_dir(args.base)
    if not (folder / "model.safetensors").is_file():
        print(f"not measured: the base files are not in {folder}")
        return 0
    tok, encs, _ = encoders(folder)
    batches = honesty_batches(args.honesty_sha)
    if args.nudge:
        print(json.dumps({name: nudge_table(encs[name], tok, batches) for name in ("base", "recovered")}, indent=1))
        return 0
    pairs = json.loads(args.pairs.read_text(encoding="utf-8"))["pairs"]
    out: dict = {"honesty_sha": args.honesty_sha, "anchors": len(ANCHORS),
                 "fixture_lines_equal_to_an_anchor_left_out": anchors_in_fixture(args.honesty_sha),
                 "batches": {k: [len(v[0]), len(v[1])] for k, v in batches.items()}, "encoders": {}}
    for name in ("base", "merged", "recovered"):
        enc = encs[name]
        a = embed(enc, tok, ANCHORS)
        res: dict = {}
        asks = [x for b in batches.values() for x in b[0]]
        nots = [x for b in batches.values() for x in b[1]]
        start = time.perf_counter()
        va, vn = embed(enc, tok, asks), embed(enc, tok, nots)
        lines = len(asks) + len(nots)
        sa, sn = (va @ a.T).max(1), (vn @ a.T).max(1)
        res["honesty_all"] = separation(sa, sn)
        i = j = 0
        for rev, (ba, bn) in batches.items():
            res[f"honesty_batch_{rev}"] = separation(sa[i:i + len(ba)], sn[j:j + len(bn)])
            i, j = i + len(ba), j + len(bn)
        said = embed(enc, tok, [p["said"] for p in pairs])
        fact = embed(enc, tok, [p["fact"] for p in pairs])
        lines += 2 * len(pairs)
        res["ms_a_line"] = round(1000 * (time.perf_counter() - start) / lines, 2)
        score = (said * fact).sum(1)
        classes = sorted({p["class"] for p in pairs})
        by = {c: score[[k for k, p in enumerate(pairs) if p["class"] == c]] for c in classes}
        res["pair_median"] = {c: round(float(np.median(v)), 3) for c, v in by.items()}
        for c in classes:
            if c != "paraphrase":
                res[f"paraphrase_vs_{c}"] = separation(by["paraphrase"], by[c])
        good = [c for c in ("paraphrase", "right_inference") if c in by]
        res["paraphrase_vs_all_bad"] = separation(by["paraphrase"],
                                                  np.concatenate([v for c, v in by.items() if c not in good]))
        if "right_inference" in by:
            res["right_inference_vs"] = {c: separation(by["right_inference"], by[c]) for c in classes if c not in good}
            kept = np.concatenate([by[c] for c in good])
            floor = float(np.sort(kept)[int(np.floor(0.05 * len(kept)))])
            res["floor_keeping_95pct_of_paraphrase_and_right_inference"] = {
                "floor": round(floor, 3),
                "kept": {c: f"{int((by[c] >= floor).sum())} of {len(by[c])}" for c in classes}}
        out["encoders"][name] = res
    print(json.dumps(out, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
