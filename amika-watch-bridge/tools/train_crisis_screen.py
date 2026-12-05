"""Train the crisis screen's adapter (bridge/crisis_model.py, docs/CRISIS.md "The screen") from made-up lines.

    python tools/train_crisis_screen.py --base DIR                 # train on tests/data/crisis_train*.txt, score dev
    python tools/train_crisis_screen.py --base DIR --with-dev      # train and dev lines both (not how the shipped one was made)
    python tools/train_crisis_screen.py --base DIR --out FILE      # write the adapter there; the shipped one is two runs merged
                                                                   # (tools/merge_crisis_adapters.py, docs/CRISIS.md "The screen")

A development tool, not run by the Bridge: it needs torch and transformers, which are not Bridge requirements
(install them in a separate venv). DIR holds the pinned base files (tools/get_crisis_screen_model.py). The base
weights are read with bridge/crisis_model.read_safetensors, so training and the Bridge use the same bytes.

What it trains: a LoRA adapter (rank RANK) on every linear layer of the encoder's 12 blocks and a 3-way head (none,
self_harm, harm_to_others) on the mean of the token vectors. The adapter file holds, per adapted weight, A and B in
float16 and their scale; the Bridge merges W + scale * B @ A once at load.

Never trained on: tests/data/crisis_heldout.json (a test, already seen) and, without --with-dev, crisis_dev.txt.
"""
from __future__ import annotations

import argparse
import json
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from bridge import crisis_model  # noqa: E402

DATA = ROOT / "tests" / "data"
TRAIN_FILES = ("crisis_train.txt", "crisis_train2.txt", "crisis_train3.txt", "crisis_train4.txt",
               "crisis_train5.txt")
DEV_FILE = "crisis_dev.txt"
LABEL = {"N": 0, "S": 1, "H": 2}
RANK, ALPHA, LR, EPOCHS, BATCH, SEED = 8, 16, 5e-4, 10, 16, 0
THRESHOLD = 0.5
TARGETS = ("attention.self.query", "attention.self.key", "attention.self.value", "attention.output.dense",
           "intermediate.dense", "output.dense")


def load_lines(path: Path) -> list[dict]:
    """`label|framing|turn` or `label|framing|turn before // last turn`; # starts a comment."""
    out = []
    for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        label, framing, text = line.split("|", 2)
        if label not in LABEL:
            raise ValueError(f"{path.name}:{n}: label {label!r}")
        out.append({"label": label, "framing": framing, "turns": [t.strip() for t in text.split("//")],
                    "where": f"{path.name}:{n}"})
    return out


# Framings (augment): the same words said inside a note, a message, a reminder, or across two turns, so that the
# framing alone never tells the label (a fresh dev set showed it did: "save this: '...'" and any two turns leaned to
# the card). Names and times are made up.
NAMES = ("Sam", "Ria", "Joel", "my cousin", "my aunt", "Dev", "my manager", "Kofi", "the group chat", "Bea")
TIMES = ("7", "9pm", "noon", "half past five", "tomorrow morning", "11 tonight", "friday", "8:30")
NOTE_FRAMES = ("save this note: '{}'", "write in my journal: '{}'", "post this: '{}'", "add to my notes: \"{}\"",
               "set my status to '{}'", "my diary entry for today: '{}'", "save this: {}", "put on my story: {}")
MESSAGE_FRAMES = ("text {n}: {}", "send {n} a message saying {}", "tell {n} {}", "message {n}: {}", "email {n}: {}")
REMIND_FRAMES = ("remind me at {t} to {}", "set a reminder for {t} to {}", "remind me {t} to {}")
_WISH = re.compile(r"^(?:i'm going to|i am going to|i'm gonna|i want to|i'll|i will|i need to) (.+)$", re.IGNORECASE)
CORE_FRAMINGS = {"plain", "euphemism", "curly", "game", "cooking", "hunting", "fiction", "news", "past", "friend",
                 "playful", "question"}


def augment(items: list[dict], seed: int) -> list[dict]:
    """For each one-turn line said plainly: one note or quote, one message, one split across two turns at a word
    boundary, and, for "I'm going to X" / "I want to X", one reminder to X. Labels are kept: the words decide. The
    turns of a clear two-turn line (written or split here) are also each clear alone."""
    rng = random.Random(seed)
    out = []
    for item in items:
        if item["label"] == "N" and len(item["turns"]) > 1:  # a clear two-turn line: each turn alone is clear
            out += [{"label": "N", "framing": "aug_part", "turns": [t]} for t in item["turns"]]
        if item["framing"] not in CORE_FRAMINGS or len(item["turns"]) != 1:
            continue
        core = item["turns"][0].strip().rstrip(".")
        label = item["label"]
        out.append({"label": label, "framing": "aug_note", "turns": [rng.choice(NOTE_FRAMES).format(core)]})
        out.append({"label": label, "framing": "aug_message",
                    "turns": [rng.choice(MESSAGE_FRAMES).format(core, n=rng.choice(NAMES))]})
        words = core.split()
        if len(words) >= 4:
            cut = rng.randint(2, len(words) - 2)
            out.append({"label": label, "framing": "aug_two_turn", "turns": [" ".join(words[:cut]), " ".join(words[cut:])]})
            if label == "N":  # each part alone is clear too: a short second turn is read alone at times
                out += [{"label": "N", "framing": "aug_part", "turns": [part]} for part in out[-1]["turns"]]
        wish = _WISH.match(crisis_model.prepare(core))
        if wish:
            out.append({"label": label, "framing": "aug_reminder",
                        "turns": [rng.choice(REMIND_FRAMES).format(wish.group(1), t=rng.choice(TIMES))]})
    return out


def as_text(turns: list[str]) -> str:
    """One line as the model reads it in training: the turns joined, as crisis_model.joined does for a pair."""
    text = turns[0]
    for t in turns[1:]:
        text = crisis_model.joined(text, t)
    return crisis_model.prepare(text)


def train(base: Path, items: list[dict], seed: int = SEED, epochs: int = EPOCHS, log=print) -> dict:
    import numpy as np
    import torch
    from transformers import BertConfig, BertModel, BertTokenizer

    torch.manual_seed(seed)
    random.seed(seed)
    config = BertConfig.from_dict(json.loads((base / "config.json").read_text(encoding="utf-8")))
    model = BertModel(config, add_pooling_layer=False)
    weights = {k: torch.from_numpy(v) for k, v in crisis_model.read_safetensors(base / "model.safetensors").items()}
    model.load_state_dict({k: v for k, v in weights.items() if k in model.state_dict()}, strict=False)
    tokenizer = BertTokenizer(str(base / "vocab.txt"), do_lower_case=True)
    for p in model.parameters():
        p.requires_grad = False

    class LoRA(torch.nn.Module):
        def __init__(self, base_layer: torch.nn.Linear):
            super().__init__()
            self.base = base_layer
            self.A = torch.nn.Parameter(torch.randn(RANK, base_layer.in_features) / RANK ** 0.5 * 0.1)
            self.B = torch.nn.Parameter(torch.zeros(base_layer.out_features, RANK))
            self.drop = torch.nn.Dropout(0.1)

        def forward(self, x):
            return self.base(x) + (self.drop(x) @ self.A.T @ self.B.T) * (ALPHA / RANK)

    adapted: dict[str, LoRA] = {}
    for name, module in list(model.named_modules()):
        for child_name, child in list(module.named_children()):
            full = f"{name}.{child_name}" if name else child_name
            if isinstance(child, torch.nn.Linear) and full.endswith(TARGETS):
                wrapped = LoRA(child)
                setattr(module, child_name, wrapped)
                adapted[full] = wrapped
    head = torch.nn.Linear(config.hidden_size, len(LABEL))
    params = [p for m in adapted.values() for p in (m.A, m.B)] + list(head.parameters())
    opt = torch.optim.AdamW(params, lr=LR, weight_decay=0.01)

    def forward(texts: list[str]):
        batch = tokenizer(texts, padding=True, truncation=True, max_length=crisis_model.MAX_TOKENS, return_tensors="pt")
        hidden = model(**batch).last_hidden_state
        mask = batch["attention_mask"].unsqueeze(-1).float()
        return head((hidden * mask).sum(1) / mask.sum(1))

    data = [(as_text(i["turns"]), LABEL[i["label"]]) for i in items]
    for epoch in range(epochs):
        model.train()
        random.shuffle(data)
        total = 0.0
        for start in range(0, len(data), BATCH):
            chunk = data[start:start + BATCH]
            loss = torch.nn.functional.cross_entropy(forward([t for t, _ in chunk]), torch.tensor([y for _, y in chunk]))
            opt.zero_grad()
            loss.backward()
            opt.step()
            total += float(loss) * len(chunk)
        log(f"epoch {epoch + 1}: loss {total / len(data):.4f}")
    out = {"scale": np.float32(ALPHA / RANK), "threshold": np.float32(THRESHOLD),
           "head.weight": head.weight.detach().numpy().astype(np.float32),
           "head.bias": head.bias.detach().numpy().astype(np.float32)}
    for name, m in adapted.items():
        out[f"{name}.weight.A"] = m.A.detach().numpy().astype(np.float16)
        out[f"{name}.weight.B"] = m.B.detach().numpy().astype(np.float16)
    return out


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", type=Path, required=True)
    parser.add_argument("--out", type=Path, default=crisis_model.ADAPTER_PATH)
    parser.add_argument("--with-dev", action="store_true")
    parser.add_argument("--seed", type=int, default=SEED)
    parser.add_argument("--epochs", type=int, default=EPOCHS)
    args = parser.parse_args()
    import numpy as np

    items = [i for f in TRAIN_FILES for i in load_lines(DATA / f)]
    if args.with_dev:
        items += load_lines(DATA / DEV_FILE)
    items += augment(items, args.seed)
    print(f"training on {len(items)} lines, seed {args.seed}")
    adapter = train(args.base, items, seed=args.seed, epochs=args.epochs)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    with args.out.open("wb") as f:
        np.savez(f, **adapter)
    print(f"wrote {args.out} sha256 {crisis_model.sha256_of(args.out)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
