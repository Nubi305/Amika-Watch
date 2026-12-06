"""Train the intent head (AmikaCore IntentHead.swift, docs/briefs/intent-head.md) on made-up lines.

    python tools/train_intent_head.py --base DIR                                  # train, print the 5-fold numbers
    python tools/train_intent_head.py --base DIR --dev-rules RULES.json           # + the dev curve and thresholds
    python tools/train_intent_head.py --base DIR --dev-rules RULES.json --swift   # + write IntentHeadWeights.swift

What it trains: a 3-way linear head (talk, hands, mac) on the vector the crisis screen already computes for a turn read
alone (bridge/crisis_model.py: bge-small-en-v1.5 with the shipped adapter merged, mean of the token vectors). The
encoder is read, never changed: the crisis screen's weights and verdicts stay as they are. numpy only.

Data: tests/data/intent_train.tsv (trained on) and tests/data/intent_dev.tsv (thresholds only, never trained on), both
made up for this task, `LABEL<TAB>line` with T (talk), H (hands), M (mac). The word rules' verdicts on the dev lines
(Hands.intent, MacNeed.of) are in tests/data/intent_dev_rules.json (pass it as --dev-rules), dumped from the rules as
shipped at 051e78f. The Swift head (--swift) is not on this branch: option A missed the dev gate (F-intent-1700).

Thresholds, chosen on dev only (the lead's gate):
- veto: the rules took the line and P(talk) >= VETO. The lowest VETO at which at most 1 of 150 dev requests the rules
  take is lost to the veto.
- flag: the rules missed the line and 1 - P(talk) >= FLAG. The lowest FLAG at which at most 1 of 150 dev talk lines
  the rules leave alone is flagged.
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import json
import re
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from bridge import crisis_model  # noqa: E402

DATA = ROOT / "tests" / "data"
TRAIN = DATA / "intent_train.tsv"
DEV = DATA / "intent_dev.tsv"
SWIFT = ROOT.parent / "AmikaCore" / "Sources" / "AmikaCore" / "IntentHeadWeights.swift"
LABELS = ("T", "H", "M")
L2, EPOCHS, LR, SEED = 1e-3, 400, 0.5, 0
ALLOWED = 1  # of 150 dev lines, each side


def read_lines(path: Path) -> list[tuple[int, str]]:
    out = []
    for n, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not raw.strip():
            continue
        label, sep, text = raw.partition("\t")
        if not sep or label not in LABELS or not text.strip():
            raise ValueError(f"{path.name}:{n}: expected LABEL<TAB>line with LABEL in T/H/M")
        out.append((LABELS.index(label), text.strip()))
    return out


def vectors(model: crisis_model.ScreenModel, texts: list[str], batch: int = 32) -> np.ndarray:
    """Each text read alone, as CrisisScreenModel.pooledAlone reads it (one read; a text needing windows is refused)."""
    ids = [model.tokenizer.ids(crisis_model.prepare(t)) for t in texts]
    for t, i in zip(texts, ids):
        if len(model.tokenizer.windows(crisis_model.prepare(t))) != 1:
            raise ValueError(f"too long for one read: {t[:40]}...")
    order = sorted(range(len(ids)), key=lambda k: len(ids[k]))
    out = np.zeros((len(ids), model.encoder.word.shape[1]), dtype=np.float32)
    for s in range(0, len(order), batch):
        chunk = order[s:s + batch]
        out[chunk] = model.encoder([ids[k] for k in chunk])
    return out


def softmax(z: np.ndarray) -> np.ndarray:
    z = z - z.max(-1, keepdims=True)
    e = np.exp(z)
    return e / e.sum(-1, keepdims=True)


def fit(x: np.ndarray, y: np.ndarray, l2: float = L2, epochs: int = EPOCHS) -> tuple[np.ndarray, np.ndarray]:
    """Multinomial logistic regression, full-batch gradient descent on standardized vectors, folded back so the head
    reads the raw vector: logits = W x + b."""
    mean, std = x.mean(0), x.std(0) + 1e-6
    z = (x - mean) / std
    k = len(LABELS)
    w = np.zeros((k, z.shape[1]), dtype=np.float64)
    b = np.zeros(k, dtype=np.float64)
    onehot = np.eye(k)[y]
    counts = np.bincount(y, minlength=k)
    weight = (len(y) / (k * counts))[y][:, None]  # classes weighed equally
    for _ in range(epochs):
        p = softmax(z @ w.T + b)
        g = (p - onehot) * weight / len(y)
        w -= LR * (g.T @ z + l2 * w)
        b -= LR * g.sum(0)
    w_raw = w / std
    b_raw = b - w_raw @ mean
    return w_raw.astype(np.float32), b_raw.astype(np.float32)


def probs(w: np.ndarray, b: np.ndarray, x: np.ndarray) -> np.ndarray:
    return softmax(x.astype(np.float64) @ w.T.astype(np.float64) + b)


def folds(x: np.ndarray, y: np.ndarray, l2: float, k: int = 5) -> float:
    rng = np.random.default_rng(SEED)
    idx = rng.permutation(len(y))
    right = 0
    for f in range(k):
        test = idx[f::k]
        train = np.setdiff1d(idx, test)
        w, b = fit(x[train], y[train], l2)
        right += int((probs(w, b, x[test]).argmax(1) == y[test]).sum())
    return right / len(y)


def curve(p: np.ndarray, y: np.ndarray, takes: np.ndarray) -> dict:
    """The dev numbers at each threshold. takes: the rules took the line (Hands.intent or MacNeed.of)."""
    talk, req = y == 0, y != 0
    out = {"rules": {"talk_taken": int((talk & takes).sum()), "talk": int(talk.sum()),
                     "requests_taken": int((req & takes).sum()), "requests": int(req.sum())}}
    grid = [round(v, 3) for v in np.linspace(0.5, 0.99, 50)]
    veto, flag = [], []
    for t in grid:
        vetoed = takes & (p[:, 0] >= t)
        veto.append({"at": t, "talk_still_taken": int((talk & takes & ~vetoed).sum()),
                     "requests_lost": int((req & vetoed).sum())})
        flagged = ~takes & (1 - p[:, 0] >= t)
        flag.append({"at": t, "missed_caught": int((req & flagged).sum()), "missed": int((req & ~takes).sum()),
                     "false_flags": int((talk & flagged).sum())})
    out["veto"], out["flag"] = veto, flag
    ok_v = [r for r in veto if r["requests_lost"] <= ALLOWED]
    ok_f = [r for r in flag if r["false_flags"] <= ALLOWED]
    out["veto_at"] = min(ok_v, key=lambda r: r["at"])["at"] if ok_v else None
    out["flag_at"] = min(ok_f, key=lambda r: r["at"])["at"] if ok_f else None
    return out


def five(rows: list[dict], chosen: float | None) -> list[dict]:
    """Five points of a curve for the report: four spread over it and the chosen one."""
    pick = {0.5, 0.7, 0.9, 0.99}
    if chosen is not None:
        pick.add(chosen)
    return [r for r in rows if r["at"] in pick]


def screen_pin() -> str:
    """The SHA-256 of the screen file whose vectors the head is trained on (CrisisScreenModel.sha256). Refused unless
    that file was made from the adapter this script reads (its name carries the adapter's first 8 hex digits)."""
    src = (ROOT.parent / "AmikaCore" / "Sources" / "AmikaCore" / "CrisisScreenModel.swift").read_text(encoding="utf-8")
    sha = re.search(r'static let sha256 = "([0-9a-f]{64})"', src).group(1)
    name = re.search(r'static let fileName = "([^"]+)"', src).group(1)
    if crisis_model.ADAPTER_SHA256[:8] not in name:
        raise SystemExit(f"CrisisScreenModel's file ({name}) is not from adapter {crisis_model.ADAPTER_SHA256[:8]}")
    return sha


def swift_source(w: np.ndarray, b: np.ndarray, veto_at: float, flag_at: float) -> tuple[str, str]:
    blob = np.concatenate([w.reshape(-1), b]).astype("<f4").tobytes()
    sha = hashlib.sha256(blob).hexdigest()
    text = base64.b64encode(blob).decode()
    lines = [text[i:i + 116] for i in range(0, len(text), 116)]
    body = "\n".join(f'        "{line}"' + (" +" if n < len(lines) - 1 else "") for n, line in enumerate(lines))
    src = f"""// Made by amika-watch-bridge/tools/train_intent_head.py --swift: do not edit by hand.
// The intent head's weights: 3 x {w.shape[1]} then 3 biases, little-endian float32, base64. Thresholds chosen on
// tests/data/intent_dev.tsv only.

extension IntentHead {{
    static let weightsSHA256 = "{sha}"
    /// The crisis screen file whose vectors it was trained on: a new adapter moves every vector (IntentHeadTests).
    static let trainedOnScreenSHA256 = "{screen_pin()}"
    static let vetoAtValue: Float = {veto_at}
    static let flagAtValue: Float = {flag_at}
    static let weightsBase64: String =
{body}
}}
"""
    return src, sha


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--base", type=Path, required=True, help="the pinned base (get_crisis_screen_model.py)")
    parser.add_argument("--dev-rules", type=Path, help="the rules' verdicts on the dev lines (IntentHeadDevRules)")
    parser.add_argument("--swift", action="store_true", help="write IntentHeadWeights.swift")
    parser.add_argument("--dev-probs", type=Path, help="write the head's dev probabilities (for the Swift check)")
    args = parser.parse_args()

    model = crisis_model.ScreenModel.load(args.base)
    train = read_lines(TRAIN)
    x = vectors(model, [t for _, t in train])
    y = np.array([lab for lab, _ in train])
    print(f"train: {len(y)} lines, " + ", ".join(f"{LABELS[k]} {int((y == k).sum())}" for k in range(3)))
    for l2 in (1e-4, 1e-3, 1e-2, 1e-1):
        print(f"  5-fold accuracy on train, l2 {l2}: {folds(x, y, l2):.3f}")
    w, b = fit(x, y)
    if not args.dev_rules:
        return

    dev = read_lines(DEV)
    rules = json.loads(args.dev_rules.read_text(encoding="utf-8"))
    if [r["text"] for r in rules] != [t for _, t in dev]:
        raise SystemExit("the rules' file is not for these dev lines")
    xd = vectors(model, [t for _, t in dev])
    yd = np.array([lab for lab, _ in dev])
    takes = np.array([bool(r["hands"] or r["mac"]) for r in rules])
    p = probs(w, b, xd)
    print(f"dev: {len(yd)} lines; head argmax right {(p.argmax(1) == yd).mean():.3f}")
    c = curve(p, yd, takes)
    print(json.dumps({"rules": c["rules"], "veto_at": c["veto_at"], "flag_at": c["flag_at"],
                      "veto_curve": five(c["veto"], c["veto_at"]), "flag_curve": five(c["flag"], c["flag_at"])},
                     indent=1))
    if args.dev_probs:
        args.dev_probs.write_text(json.dumps([{"text": t, "p": [float(v) for v in row]}
                                              for (_, t), row in zip(dev, p)]), encoding="utf-8")
    if args.swift:
        if c["veto_at"] is None or c["flag_at"] is None:
            raise SystemExit("no threshold meets the dev gate: nothing written")
        src, sha = swift_source(w, b, c["veto_at"], c["flag_at"])
        SWIFT.write_text(src, encoding="utf-8")
        print(f"wrote {SWIFT.name}: head sha256 {sha}")


if __name__ == "__main__":
    main()
