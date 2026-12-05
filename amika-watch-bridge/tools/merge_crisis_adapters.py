"""Merge crisis-screen adapters (tools/train_crisis_screen.py) into one: the weight average of their fine-tunes.

    python tools/merge_crisis_adapters.py OUT.npz A.npz B.npz [...]

Every adapter is a LoRA on the same base (BAAI/bge-small-en-v1.5 at the pinned revision), so the average of their
merged weights, W + mean_i(s * B_i @ A_i), is itself one LoRA of rank n*r: A = [A_1; ...; A_n], B = [B_1 ... B_n] / n.
The heads are averaged. The result loads like any adapter (crisis_model.lora_deltas), costs the same per turn as
one adapter, and still merges into plain weights (docs/CRISIS.md "The screen"; the phone port in round 2).

The shipped adapter is ad4 (train 1-3) merged with ad7 (train 1-5), seed 0 each: docs/CRISIS.md has the numbers.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np


def merge(adapters: list[dict[str, np.ndarray]]) -> dict[str, np.ndarray]:
    n = len(adapters)
    if n < 1:
        raise ValueError("no adapters")
    if len({float(a["scale"]) for a in adapters}) != 1 or len({frozenset(a) for a in adapters}) != 1:
        raise ValueError("adapters differ in scale or layers")
    first = adapters[0]
    out = {"scale": first["scale"], "threshold": first["threshold"],
           "head.weight": (sum(a["head.weight"].astype(np.float32) for a in adapters) / n).astype(np.float32),
           "head.bias": (sum(a["head.bias"].astype(np.float32) for a in adapters) / n).astype(np.float32)}
    for key in first:
        if key.endswith(".A"):
            out[key] = np.concatenate([a[key] for a in adapters], 0).astype(np.float16)
        elif key.endswith(".B"):
            out[key] = (np.concatenate([a[key].astype(np.float32) for a in adapters], 1) / n).astype(np.float16)
    return out


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print(__doc__, file=sys.stderr)
        return 2
    out, *ins = (Path(a) for a in argv)
    merged = merge([dict(np.load(p)) for p in ins])
    with out.open("wb") as f:
        np.savez(f, **merged)
    sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
    from bridge import crisis_model
    print(f"wrote {out} sha256 {crisis_model.sha256_of(out)}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
