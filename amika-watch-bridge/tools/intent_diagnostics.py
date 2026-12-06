"""Where is the intent signal? An offline diagnostic for the intent head (F-intent-1700), Python only, never shipped.

    python tools/intent_diagnostics.py --base DIR [--variants A,V1,V2] [--cache DIR]

Each variant reads tests/data/intent_train.tsv (and intent_train_extra.tsv when present), picks its head by 5-fold CV
on train only (linear or a small MLP, a few sizes), then scores tests/data/intent_dev.tsv ONCE against the word rules'
verdicts (intent_dev_rules.json), 3-way (talk, hands, mac) and 2-way (talk, request):
- A:  the crisis encoder's mean-pooled last layer (what option A read).
- V1: plain bge-small (no crisis adapter), mean-pooled last layer. Diagnostic only.
- V2: the crisis encoder's mean-pooled layers 3, 6, 9 and 12 and the first token's last-layer vector, concatenated:
      what the screen already computes when it reads a turn alone, with no second weight set.
"""
from __future__ import annotations

import argparse
import json
import sys
import time
from pathlib import Path

import numpy as np
from scipy.special import erf

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "tools"))

import train_intent_head as T  # noqa: E402
from bridge import crisis_model  # noqa: E402

EXTRA = T.DATA / "intent_train_extra.tsv"
RULES = T.DATA / "intent_dev_rules.json"
LAYERS = (3, 6, 9, 12)
REPORT_AT = (0.5, 0.7, 0.9, 0.96, 0.98)
GRID = [(0, 1e-3, 400), (32, 1e-3, 200), (32, 1e-2, 600), (128, 1e-3, 200), (128, 1e-2, 600)]


def features(enc: crisis_model.Encoder, batch: list[list[int]], kind: str) -> np.ndarray:
    """crisis_model.Encoder.__call__, keeping the pooled vector of the layers a variant reads."""
    n, length = len(batch), max(len(ids) for ids in batch)
    ids = np.zeros((n, length), dtype=np.int64)
    mask = np.zeros((n, length), dtype=np.float32)
    for row, seq in enumerate(batch):
        ids[row, :len(seq)] = seq
        mask[row, :len(seq)] = 1.0
    x = enc.word[ids] + enc.pos[:length][None] + enc.type0
    x = crisis_model._layer_norm(x, enc.ln_w, enc.ln_b, enc.eps)
    hidden = x.shape[-1]
    dh = hidden // enc.heads
    bias = ((1.0 - mask) * np.finfo(np.float32).min)[:, None, None, :]
    m = mask[..., None]
    kept = []
    for i, layer in enumerate(enc.layers, 1):
        qkv = x @ layer.qkv_w + layer.qkv_b
        q, k, v = (qkv[..., j * hidden:(j + 1) * hidden].reshape(n, length, enc.heads, dh).transpose(0, 2, 1, 3)
                   for j in range(3))
        scores = q @ k.transpose(0, 1, 3, 2) / np.sqrt(dh) + bias
        scores = np.exp(scores - scores.max(-1, keepdims=True))
        scores /= scores.sum(-1, keepdims=True)
        att = (scores @ v).transpose(0, 2, 1, 3).reshape(n, length, hidden)
        x = crisis_model._layer_norm(att @ layer.out_w + layer.out_b + x, layer.ln1_w, layer.ln1_b, enc.eps)
        h = x @ layer.ff1_w + layer.ff1_b
        h = 0.5 * h * (1.0 + erf(h / np.sqrt(2.0)))
        x = crisis_model._layer_norm(h @ layer.ff2_w + layer.ff2_b + x, layer.ln2_w, layer.ln2_b, enc.eps)
        if kind == "V2" and i in LAYERS:
            kept.append((x * m).sum(1) / m.sum(1))
    if kind == "V2":
        return np.concatenate(kept + [x[:, 0]], axis=1)
    return (x * m).sum(1) / m.sum(1)


def vectors(enc, tok, texts: list[str], kind: str, batch: int = 32) -> np.ndarray:
    ids = [tok.ids(crisis_model.prepare(t)) for t in texts]
    order = sorted(range(len(ids)), key=lambda k: len(ids[k]))
    out = None
    for s in range(0, len(order), batch):
        chunk = order[s:s + batch]
        f = features(enc, [ids[k] for k in chunk], kind)
        if out is None:
            out = np.zeros((len(ids), f.shape[1]), dtype=np.float32)
        out[chunk] = f
    return out


def mlp_fit(x: np.ndarray, y: np.ndarray, k: int, h: int, l2: float, epochs: int, seed: int = 0):
    """Standardized inputs; h == 0: linear (T.fit). Full-batch Adam, classes weighed equally."""
    if h == 0:
        w, b = T.fit(x, y, l2, epochs) if k == 3 else fit_linear_k(x, y, k, l2, epochs)
        return lambda xx: T.probs(w, b, xx)
    rng = np.random.default_rng(seed)
    mean, std = x.mean(0), x.std(0) + 1e-6
    z = (x - mean) / std
    params = [rng.normal(0, np.sqrt(2 / z.shape[1]), (z.shape[1], h)), np.zeros(h),
              rng.normal(0, np.sqrt(1 / h), (h, k)), np.zeros(k)]
    onehot = np.eye(k)[y]
    weight = (len(y) / (k * np.bincount(y, minlength=k)))[y][:, None]
    m1 = [np.zeros_like(p) for p in params]
    m2 = [np.zeros_like(p) for p in params]
    for t in range(1, epochs + 1):
        w1, b1, w2, b2 = params
        a = np.maximum(z @ w1 + b1, 0)
        g = (T.softmax(a @ w2 + b2) - onehot) * weight / len(y)
        ga = g @ w2.T * (a > 0)
        grads = [z.T @ ga + l2 * w1, ga.sum(0), a.T @ g + l2 * w2, g.sum(0)]
        for i, (p, gr) in enumerate(zip(params, grads)):
            m1[i] = 0.9 * m1[i] + 0.1 * gr
            m2[i] = 0.999 * m2[i] + 0.001 * gr * gr
            p -= 0.05 * (m1[i] / (1 - 0.9 ** t)) / (np.sqrt(m2[i] / (1 - 0.999 ** t)) + 1e-8)
    w1, b1, w2, b2 = params
    return lambda xx: T.softmax(np.maximum(((xx - mean) / std) @ w1 + b1, 0) @ w2 + b2)


def fit_linear_k(x, y, k, l2, epochs):
    """T.fit for k classes (T.fit is 3-way)."""
    mean, std = x.mean(0), x.std(0) + 1e-6
    z = (x - mean) / std
    w, b = np.zeros((k, z.shape[1])), np.zeros(k)
    onehot = np.eye(k)[y]
    weight = (len(y) / (k * np.bincount(y, minlength=k)))[y][:, None]
    for _ in range(epochs):
        g = (T.softmax(z @ w.T + b) - onehot) * weight / len(y)
        w -= T.LR * (g.T @ z + l2 * w)
        b -= T.LR * g.sum(0)
    w_raw = w / std
    return w_raw.astype(np.float32), (b - w_raw @ mean).astype(np.float32)


def cv(x, y, k, cfg, folds=5) -> float:
    idx = np.random.default_rng(T.SEED).permutation(len(y))
    right = 0
    for f in range(folds):
        test = idx[f::folds]
        train = np.setdiff1d(idx, test)
        right += int((mlp_fit(x[train], y[train], k, *cfg)(x[test]).argmax(1) == y[test]).sum())
    return right / len(y)


def first_ok(rows, key) -> dict | None:
    ok = [r for r in rows if key(r)]
    return min(ok, key=lambda r: r["at"]) if ok else None


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--base", type=Path, required=True)
    parser.add_argument("--variants", default="A,V1,V2")
    parser.add_argument("--cache", type=Path)
    args = parser.parse_args()

    screen = crisis_model.ScreenModel.load(args.base)
    plain = None
    train = T.read_lines(T.TRAIN) + (T.read_lines(EXTRA) if EXTRA.exists() else [])
    dev = T.read_lines(T.DEV)
    rules = json.loads(RULES.read_text(encoding="utf-8"))
    assert [r["text"] for r in rules] == [t for _, t in dev]
    takes = np.array([bool(r["hands"] or r["mac"]) for r in rules])
    y3, yd3 = np.array([lab for lab, _ in train]), np.array([lab for lab, _ in dev])
    print(f"train {len(y3)} ({', '.join(f'{T.LABELS[k]} {int((y3 == k).sum())}' for k in range(3))}); dev {len(yd3)}")
    report = {}
    for kind in args.variants.split(","):
        t0 = time.time()
        if kind == "V1":
            if plain is None:
                config = json.loads((args.base / "config.json").read_text(encoding="utf-8"))
                plain = crisis_model.Encoder(crisis_model.read_safetensors(args.base / "model.safetensors"), config)
            enc = plain
        else:
            enc = screen.encoder
        cache = args.cache / f"{kind}.npz" if args.cache else None
        texts = [t for _, t in train] + [t for _, t in dev]
        if cache and cache.exists() and list(np.load(cache, allow_pickle=True)["texts"]) == texts:
            allx = np.load(cache, allow_pickle=True)["x"]
        else:
            allx = vectors(enc, screen.tokenizer, texts, "V2" if kind == "V2" else kind)
            if cache:
                np.savez(cache, x=allx, texts=np.array(texts, dtype=object))
        x, xd = allx[:len(train)], allx[len(train):]
        read_s = time.time() - t0
        out = {"dims": int(x.shape[1]), "vector_seconds": round(read_s, 1)}
        for k, (y, yd) in {3: (y3, yd3), 2: (np.minimum(y3, 1), np.minimum(yd3, 1))}.items():
            t1 = time.time()
            scores = {cfg: cv(x, y, k, cfg) for cfg in GRID}
            best = max(scores, key=scores.get)
            p = mlp_fit(x, y, k, *best)(xd)
            c = T.curve(p, yd, takes)
            veto = first_ok(c["veto"], lambda r: r["requests_lost"] <= 1 and r["talk_still_taken"] <= 1)
            flag = first_ok(c["flag"], lambda r: r["false_flags"] <= 1 and r["missed_caught"] * 2 >= r["missed"])
            out[f"{k}-way"] = {
                "cv": {f"h{h} l2 {l2} ep {e}": round(s, 3) for (h, l2, e), s in scores.items()},
                "chosen": f"h{best[0]} l2 {best[1]} ep {best[2]}",
                "dev_argmax": round(float((p.argmax(1) == yd).mean()), 3),
                "veto": [r for r in c["veto"] if r["at"] in REPORT_AT],
                "flag": [r for r in c["flag"] if r["at"] in REPORT_AT],
                "veto_first_lost_le1": c["veto_at"], "flag_first_false_le1": c["flag_at"],
                "veto_gate_met_at": veto and veto["at"], "flag_gate_met_at": flag and flag["at"],
                "flag_at_first_false_le1": next((r for r in c["flag"] if r["at"] == c["flag_at"]), None),
                "veto_at_first_lost_le1": next((r for r in c["veto"] if r["at"] == c["veto_at"]), None),
                "head_seconds": round(time.time() - t1, 1)}
        report[kind] = out
        print(json.dumps({kind: out}, indent=1, default=float), flush=True)
    print("RULES", json.dumps(T.curve(np.zeros((len(yd3), 3)), yd3, takes)["rules"]))


if __name__ == "__main__":
    main()
