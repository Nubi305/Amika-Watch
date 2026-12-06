"""V3 of the intent diagnostic (tools/intent_diagnostics.py): the intent head with its own rank-8 LoRA on plain
bge-small. Offline only: never shipped, not approved for the app. Needs torch and transformers in a separate venv.

    python tools/intent_lora_offline.py --base DIR --time-one-epoch     # time one epoch, nothing else
    python tools/intent_lora_offline.py --base DIR --epochs N           # train, then score dev once (3-way and 2-way)

Fixed settings (no search): rank 8, alpha 16, lr 5e-4, batch 16, on every linear layer of the 12 blocks; a 3-way head
on the mean of the token vectors. The 2-way numbers merge hands and mac in the 3-way head's output.
"""
from __future__ import annotations

import argparse
import json
import random
import sys
import time
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "tools"))

import train_intent_head as T  # noqa: E402
from bridge import crisis_model  # noqa: E402

RANK, ALPHA, LR, BATCH, SEED = 8, 16, 5e-4, 16, 0
TARGETS = ("attention.self.query", "attention.self.key", "attention.self.value", "attention.output.dense",
           "intermediate.dense", "output.dense")
EXTRA = T.DATA / "intent_train_extra.tsv"


def build(base: Path):
    import torch
    from transformers import BertConfig, BertModel, BertTokenizer

    torch.manual_seed(SEED)
    random.seed(SEED)
    config = BertConfig.from_dict(json.loads((base / "config.json").read_text(encoding="utf-8")))
    model = BertModel(config, add_pooling_layer=False)
    weights = {k: torch.from_numpy(v) for k, v in crisis_model.read_safetensors(base / "model.safetensors").items()}
    model.load_state_dict({k: v for k, v in weights.items() if k in model.state_dict()}, strict=False)
    tokenizer = BertTokenizer(str(base / "vocab.txt"), do_lower_case=True)
    for p in model.parameters():
        p.requires_grad = False

    class LoRA(torch.nn.Module):
        def __init__(self, layer: torch.nn.Linear):
            super().__init__()
            self.base = layer
            self.A = torch.nn.Parameter(torch.randn(RANK, layer.in_features) / RANK ** 0.5 * 0.1)
            self.B = torch.nn.Parameter(torch.zeros(layer.out_features, RANK))
            self.drop = torch.nn.Dropout(0.1)

        def forward(self, x):
            return self.base(x) + (self.drop(x) @ self.A.T @ self.B.T) * (ALPHA / RANK)

    adapted = []
    for name, module in list(model.named_modules()):
        for child_name, child in list(module.named_children()):
            full = f"{name}.{child_name}" if name else child_name
            if isinstance(child, torch.nn.Linear) and full.endswith(TARGETS):
                wrapped = LoRA(child)
                setattr(module, child_name, wrapped)
                adapted.append(wrapped)
    head = torch.nn.Linear(config.hidden_size, 3)
    params = [p for m in adapted for p in (m.A, m.B)] + list(head.parameters())
    opt = torch.optim.AdamW(params, lr=LR, weight_decay=0.01)

    def forward(texts):
        batch = tokenizer(texts, padding=True, truncation=True, max_length=crisis_model.MAX_TOKENS, return_tensors="pt")
        hidden = model(**batch).last_hidden_state
        mask = batch["attention_mask"].unsqueeze(-1).float()
        return head((hidden * mask).sum(1) / mask.sum(1))

    return torch, model, forward, opt


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--base", type=Path, required=True)
    parser.add_argument("--epochs", type=int, default=4)
    parser.add_argument("--time-one-epoch", action="store_true")
    args = parser.parse_args()
    torch, model, forward, opt = build(args.base)
    train = T.read_lines(T.TRAIN) + (T.read_lines(EXTRA) if EXTRA.exists() else [])
    counts = np.bincount([y for y, _ in train], minlength=3)
    class_weight = torch.tensor(len(train) / (3 * counts), dtype=torch.float32)
    data = [(t, y) for y, t in train]
    epochs = 1 if args.time_one_epoch else args.epochs
    for epoch in range(epochs):
        t0 = time.time()
        model.train()
        random.shuffle(data)
        total = 0.0
        for start in range(0, len(data), BATCH):
            chunk = data[start:start + BATCH]
            loss = torch.nn.functional.cross_entropy(forward([t for t, _ in chunk]), torch.tensor([y for _, y in chunk]),
                                                     weight=class_weight)
            opt.zero_grad()
            loss.backward()
            opt.step()
            total += float(loss) * len(chunk)
        print(f"epoch {epoch + 1}: loss {total / len(data):.4f}, {time.time() - t0:.0f} s on {len(data)} lines", flush=True)
    if args.time_one_epoch:
        return
    dev = T.read_lines(T.DEV)
    rules = json.loads((T.DATA / "intent_dev_rules.json").read_text(encoding="utf-8"))
    assert [r["text"] for r in rules] == [t for _, t in dev]
    takes = np.array([bool(r["hands"] or r["mac"]) for r in rules])
    model.eval()
    with torch.no_grad():
        p = np.concatenate([torch.softmax(forward([t for _, t in dev[s:s + 64]]), -1).numpy()
                            for s in range(0, len(dev), 64)])
    yd = np.array([y for y, _ in dev])
    for k, (pp, yy) in {3: (p, yd), 2: (np.stack([p[:, 0], 1 - p[:, 0]], 1), np.minimum(yd, 1))}.items():
        c = T.curve(pp, yy, takes)
        print(json.dumps({f"{k}-way": {
            "dev_argmax": round(float((pp.argmax(1) == yy).mean()), 3),
            "veto": [r for r in c["veto"] if r["at"] in (0.5, 0.7, 0.9, 0.96, 0.98)],
            "flag": [r for r in c["flag"] if r["at"] in (0.5, 0.7, 0.9, 0.96, 0.98)],
            "veto_first_lost_le1": c["veto_at"], "flag_first_false_le1": c["flag_at"],
            "veto_gate": next((r["at"] for r in c["veto"] if r["requests_lost"] <= 1 and r["talk_still_taken"] <= 1), None),
            "flag_gate": next((r["at"] for r in c["flag"] if r["false_flags"] <= 1 and 2 * r["missed_caught"] >= r["missed"]), None)}},
            indent=1))


if __name__ == "__main__":
    main()
