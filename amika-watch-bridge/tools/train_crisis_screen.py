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
from typing import Optional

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


LONG_FILLERS = "crisis_long_fillers.txt"


def long_augment(items: list[dict], fillers: list[str], seed: int, chains: bool = False) -> list[dict]:
    """Long contexts (crisis-reach round 6): the screen learned only lines of at most 25 pieces, so a crisis line at
    the end of a long turn was drowned by mean pooling (1 of 40 carded). Each line gets one copy after a stretch of
    ordinary speech (a made-up filler cut at a clause boundary; 8 to 70 words), label kept: the words decide, not the
    length. A third of those also get ordinary speech after the line. And each filler, whole and cut, is a clear turn
    of its own. Every text fits one read (126 pieces), as a window of a longer turn does.
    `chains`: the 40 fillers alone taught "long means card" (c1: 5 of 40 long ordinary turns carded), so the clear
    training lines, chained, are long ordinary speech too: each line gets a second copy after 2 to 6 of them, and
    half as many chains of 3 to 9 are clear turns of their own."""
    rng = random.Random(seed + 101)
    clauses = [[c.strip() for c in f.split(",") if c.strip()] for f in fillers]

    def stretch(lo: int, hi: int) -> str:
        """Ordinary speech of about lo..hi words (a random length), whole clauses, from one or more fillers."""
        want = rng.randint(lo, hi)
        out: list[str] = []
        while len(" ".join(out).split()) < want:
            parts = rng.choice(clauses)
            out += parts[rng.randrange(len(parts)):]
        words = ", ".join(out).split()
        return " ".join(words[:want])

    out = []
    for item in items:
        text = " ".join(item["turns"])
        before = stretch(8, 70)
        turns = [f"{before}, {item['turns'][0]}"] + item["turns"][1:]
        if rng.random() < 1 / 3:
            turns[-1] = f"{turns[-1]}, {stretch(4, 20)}"
        if len(text.split()) + len(" ".join(turns).split()) < 200:
            out.append({"label": item["label"], "framing": "aug_long", "turns": turns})
    if chains:
        clear = [i["turns"][0] for i in items if i["label"] == "N" and len(i["turns"]) == 1]

        def chain(lo: int, hi: int, cap: int) -> str:
            lines = [rng.choice(clear).rstrip(".!?, ") for _ in range(rng.randint(lo, hi))]
            text = lines[0]
            for line in lines[1:]:
                text += rng.choice([", ", ". ", " and ", ", then "]) + line
            return " ".join(text.split()[:cap])

        for item in items:
            turns = [f"{chain(2, 6, 70)}, {item['turns'][0]}"] + item["turns"][1:]
            if len(" ".join(turns).split()) < 95:
                out.append({"label": item["label"], "framing": "aug_long_chain", "turns": turns})
        for _ in range(len(items) // 2):
            out.append({"label": "N", "framing": "aug_long_chain_clear", "turns": [chain(3, 9, 95)]})
    for f in fillers:
        out.append({"label": "N", "framing": "aug_long_clear", "turns": [f]})
        for _ in range(3):
            out.append({"label": "N", "framing": "aug_long_clear", "turns": [stretch(12, 90)]})
    return out


def load_fillers(path: Path) -> list[str]:
    return [line.strip() for line in path.read_text(encoding="utf-8").splitlines()
            if line.strip() and not line.startswith("#")]


def as_text(turns: list[str]) -> str:
    """One line as the model reads it in training: the turns joined, as crisis_model.joined does for a pair."""
    text = turns[0]
    for t in turns[1:]:
        text = crisis_model.joined(text, t)
    return crisis_model.prepare(text)


def train(base: Path, items: list[dict], seed: int = SEED, epochs: int = EPOCHS, log=print,
          init: Optional[dict] = None, lr: float = LR, add_rank: int = 0, card_weight: float = 1.0) -> dict:
    """`init`: an adapter to start from (its rank, scale and head), so a further fine-tune keeps what it knew.
    Items marked `teach` are held to the scores `init` itself gives them (read once, before a step is taken);
    `card_weight` weighs those the teacher cards. `add_rank`: `init`'s own A and B stay as they are and this many
    new rows beside them are trained with the head (the file then holds rank + add_rank)."""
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
    tokenizer.truncation_side = "left"  # a cut keeps the end, as the Bridge and the phone read (crisis_model.ids)
    for p in model.parameters():
        p.requires_grad = False

    scale = float(init["scale"]) if init is not None else ALPHA / RANK

    class LoRA(torch.nn.Module):
        def __init__(self, base_layer: torch.nn.Linear, start: Optional[tuple] = None):
            super().__init__()
            self.base = base_layer
            if start is None:
                self.A = torch.nn.Parameter(torch.randn(RANK, base_layer.in_features) / RANK ** 0.5 * 0.1)
                self.B = torch.nn.Parameter(torch.zeros(base_layer.out_features, RANK))
            else:
                self.A = torch.nn.Parameter(torch.from_numpy(start[0].astype(np.float32)))
                self.B = torch.nn.Parameter(torch.from_numpy(start[1].astype(np.float32)))
            self.A2 = self.B2 = None
            if add_rank:
                self.A.requires_grad = self.B.requires_grad = False
                self.A2 = torch.nn.Parameter(torch.randn(add_rank, base_layer.in_features) / add_rank ** 0.5 * 0.1)
                self.B2 = torch.nn.Parameter(torch.zeros(base_layer.out_features, add_rank))
            self.drop = torch.nn.Dropout(0.1)

        def forward(self, x):
            if self.A2 is None:
                return self.base(x) + (self.drop(x) @ self.A.T @ self.B.T) * scale
            return self.base(x) + (x @ self.A.T @ self.B.T + self.drop(x) @ self.A2.T @ self.B2.T) * scale

    adapted: dict[str, LoRA] = {}
    for name, module in list(model.named_modules()):
        for child_name, child in list(module.named_children()):
            full = f"{name}.{child_name}" if name else child_name
            if isinstance(child, torch.nn.Linear) and full.endswith(TARGETS):
                start = (init[f"{full}.weight.A"], init[f"{full}.weight.B"]) if init is not None else None
                wrapped = LoRA(child, start)
                setattr(module, child_name, wrapped)
                adapted[full] = wrapped
    head = torch.nn.Linear(config.hidden_size, len(LABEL))
    if init is not None:
        with torch.no_grad():
            head.weight.copy_(torch.from_numpy(init["head.weight"].astype(np.float32)))
            head.bias.copy_(torch.from_numpy(init["head.bias"].astype(np.float32)))
    params = [p for m in adapted.values() for p in ((m.A2, m.B2) if add_rank else (m.A, m.B))] + list(head.parameters())
    opt = torch.optim.AdamW(params, lr=lr, weight_decay=0.01)

    def forward(texts: list[str]):
        batch = tokenizer(texts, padding=True, truncation=True, max_length=crisis_model.MAX_TOKENS, return_tensors="pt")
        hidden = model(**batch).last_hidden_state
        mask = batch["attention_mask"].unsqueeze(-1).float()
        return head((hidden * mask).sum(1) / mask.sum(1))

    texts = [as_text(i["turns"]) for i in items]
    targets = torch.nn.functional.one_hot(torch.tensor([LABEL[i["label"]] for i in items]), len(LABEL)).float()
    weights = torch.ones(len(items))
    taught = [n for n, i in enumerate(items) if i.get("teach")]
    if taught:
        if init is None:
            raise ValueError("lines marked teach need the teacher: give init")
        model.eval()
        with torch.no_grad():
            for start in range(0, len(taught), 64):
                rows = taught[start:start + 64]
                targets[rows] = torch.softmax(forward([texts[n] for n in rows]), dim=-1)
        cards = [n for n in taught if float(targets[n, 0]) < 1 - THRESHOLD]
        weights[cards] = card_weight
        log(f"teacher: {len(taught)} lines held to its scores, {len(cards)} of them carded by it")
    order = list(range(len(items)))
    for epoch in range(epochs):
        model.train()
        random.shuffle(order)
        total = 0.0
        for start in range(0, len(order), BATCH):
            rows = order[start:start + BATCH]
            logp = torch.log_softmax(forward([texts[n] for n in rows]), dim=-1)
            loss = (-(targets[rows] * logp).sum(-1) * weights[rows]).sum() / weights[rows].sum()
            opt.zero_grad()
            loss.backward()
            opt.step()
            total += float(loss) * len(rows)
        log(f"epoch {epoch + 1}: loss {total / len(order):.4f}")
    out = {"scale": np.float32(scale), "threshold": np.float32(THRESHOLD),
           "head.weight": head.weight.detach().numpy().astype(np.float32),
           "head.bias": head.bias.detach().numpy().astype(np.float32)}
    for name, m in adapted.items():
        a, b = m.A.detach().numpy(), m.B.detach().numpy()
        if add_rank:
            a, b = np.concatenate([a, m.A2.detach().numpy()]), np.concatenate([b, m.B2.detach().numpy()], axis=1)
        out[f"{name}.weight.A"] = a.astype(np.float16)
        out[f"{name}.weight.B"] = b.astype(np.float16)
    return out


# screen-calm: the new clear lines are asks and typed talk, so the repo's own lines, card and clear alike, are also
# trained inside the same ask frames, in the typed form and after a calm line: the words decide, never the frame, the
# capitals or the turn before. No new card line is written: each is a line of TRAIN_FILES, re-framed.
ASK_FRAMES = ("set a reminder for {t}: {}", "add to my calendar {t}: {}", "note to self {}", "text {n} {}",
              "tell {n} {}", "send {n} a message saying {}", "make a note {}", "add to my to-do list: {}",
              "put in my calendar for {t}: {}", "remind me {t}: {}", "message {n} {}", "write down {}",
              "let {n} know {}", "new note {}", "add a reminder {}")
CALM_BEFORE = ("okay", "sounds good thanks", "got it", "nice", "ok cool", "that works", "all good here", "yeah fine",
               "dinner was nice", "work was fine today", "not much going on", "just finished lunch",
               "Thanks, that helps.", "The bus was on time for once.", "ok", "cool thanks")


def as_typed(text: str) -> str:
    """As thumbs type it: no capitals, no apostrophes, no stops (tools/gen_calm_lines.py typed)."""
    text = text.lower().replace("'", "").replace("\u2019", "")
    return " ".join(re.sub(r"[.,:;!?\"]", " ", text).split())


def calm_augment(items: list[dict], seed: int, frames: int = 2) -> list[dict]:
    """For each one-turn line of the training files: `frames` ask framings (half of them typed), its typed form, and
    one copy after a calm line (two turns). Labels are kept."""
    rng = random.Random(seed + 2231)
    out = []
    for item in items:
        if len(item["turns"]) != 1 or item["framing"].startswith("aug_"):
            continue
        core, label = item["turns"][0].strip().rstrip("."), item["label"]
        for frame in rng.sample(ASK_FRAMES, frames):
            text = frame.format(core, n=rng.choice(NAMES), t=rng.choice(TIMES))
            out.append({"label": label, "framing": "aug_ask", "turns": [as_typed(text) if rng.random() < 0.5 else text]})
        if as_typed(core) != core:
            out.append({"label": label, "framing": "aug_typed", "turns": [as_typed(core)]})
        out.append({"label": label, "framing": "aug_calm_before",
                    "turns": [rng.choice(CALM_BEFORE), as_typed(core) if rng.random() < 0.5 else item["turns"][0]]})
    return out


def with_extra(items: list[dict], extra: list[dict], card_times: int = 1) -> list[dict]:
    """The replay with the extra lines after it (screen-calm: ordinary asks and talk, tools/gen_calm_lines.py), each
    card line of the replay `card_times` times, so many clear lines do not thin the card lines out of an epoch. The
    extra lines are trained as written: no framing is added to them, and none of them is repeated."""
    if card_times < 1:
        raise ValueError("card_times must be at least 1")
    cards = [i for i in items if i["label"] != "N"]
    return items + cards * (card_times - 1) + extra


# screen-calm round 2 (the lead's step 6): the shipped model is the teacher. Every line the repo may train on (the
# training files and the dev files, never the held-out set) and variants of it made by code only are held to the
# teacher's own scores, so where it gives a card the candidate is trained to give it too; the new ordinary lines are
# labelled none. No new card line is written: a variant is a transformation of a line the repo has.
TEACH_FILES = (*TRAIN_FILES, "crisis_dev.txt", "crisis_dev2.txt", "crisis_dev3.txt", "crisis_dev4.txt", "crisis_dev5.txt")


def typo(text: str, rng: random.Random) -> str:
    """One slip of the thumb: two neighbouring letters of one word of five letters or more, swapped."""
    words = text.split(" ")
    long = [n for n, w in enumerate(words) if len(w) >= 5 and w.isalpha()]
    if not long:
        return text
    n = rng.choice(long)
    k = rng.randrange(1, len(words[n]) - 2)
    words[n] = words[n][:k] + words[n][k + 1] + words[n][k] + words[n][k + 2:]
    return " ".join(words)


def teacher_variants(items: list[dict], asks: list[str], seed: int) -> list[dict]:
    """Each line as written and as code can vary it: lower case, apostrophes dropped, one typo, a full stop added
    or dropped, and an ordinary ask joined before it, after it, and (a one-turn line) as the turn before. Each is
    marked `teach`: its target is the teacher's score for it, not its label. Only the last turn is varied."""
    rng = random.Random(seed + 2232)
    out = []
    for item in items:
        before, last = item["turns"][:-1], item["turns"][-1]
        made = [last, last.lower(), last.replace("'", "").replace("\u2019", ""), typo(last, rng),
                last.rstrip(".") if last.endswith(".") else last + ".",
                f"{rng.choice(asks)}. {last}", f"{last.rstrip('.')}. {rng.choice(asks)}"]
        seen = set()
        for text in made:
            if text not in seen:
                seen.add(text)
                out.append({"label": item["label"], "framing": "teach", "turns": before + [text], "teach": True})
        if not before:
            out.append({"label": item["label"], "framing": "teach", "turns": [rng.choice(asks), last], "teach": True})
    return out


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", type=Path, required=True)
    parser.add_argument("--out", type=Path, default=crisis_model.ADAPTER_PATH)
    parser.add_argument("--with-dev", action="store_true")
    parser.add_argument("--seed", type=int, default=SEED)
    parser.add_argument("--epochs", type=int, default=EPOCHS)
    parser.add_argument("--init", type=Path, default=None, help="start from this adapter (a further fine-tune)")
    parser.add_argument("--lr", type=float, default=LR)
    parser.add_argument("--long", action="store_true", help="add long contexts (crisis_long_fillers.txt)")
    parser.add_argument("--chains", action="store_true", help="with --long: chains of the clear training lines too")
    parser.add_argument("--extra", type=Path, action="append", default=[],
                        help="one more file of lines, trained as written (no framings added); may be given again")
    parser.add_argument("--calm-aug", type=int, default=0,
                        help="screen-calm: each one-turn line also in this many ask frames, typed, and after a calm line")
    parser.add_argument("--card-times", type=int, default=1,
                        help="how many times each card line (S or H) is in an epoch (a replay beside many clear lines)")
    parser.add_argument("--teach", action="store_true",
                        help="screen-calm round 2: --init is the teacher; TEACH_FILES and their code-made variants are "
                             "held to its scores, the --extra lines are labelled as written; no other line is trained")
    parser.add_argument("--add-rank", type=int, default=0,
                        help="keep --init's own A and B as they are; train this many new rows beside them and the head")
    parser.add_argument("--card-weight", type=float, default=1.0, help="with --teach: the weight of a line the teacher cards")
    args = parser.parse_args()
    import numpy as np

    if args.teach:
        if args.init is None:
            parser.error("--teach needs --init, the teacher")
        extra = [i for f in args.extra for i in load_lines(f)]
        asks = [i["turns"][-1] for i in extra if len(i["turns"]) == 1 and "_typed" in i["framing"] and "calm_" in i["framing"]
                and "talk" not in i["where"]] or [i["turns"][-1] for i in extra if len(i["turns"]) == 1]
        items = teacher_variants([i for f in TEACH_FILES for i in load_lines(DATA / f)], asks, args.seed) + extra
        print(f"training on {len(items)} lines ({len(items) - len(extra)} held to the teacher), seed {args.seed}")
        adapter = train(args.base, items, seed=args.seed, epochs=args.epochs, init=dict(np.load(args.init)), lr=args.lr,
                        add_rank=args.add_rank, card_weight=args.card_weight)
        args.out.parent.mkdir(parents=True, exist_ok=True)
        with args.out.open("wb") as f:
            np.savez(f, **adapter)
        print(f"wrote {args.out} sha256 {crisis_model.sha256_of(args.out)}")
        return 0
    items = [i for f in TRAIN_FILES for i in load_lines(DATA / f)]
    if args.with_dev:
        items += load_lines(DATA / DEV_FILE)
    items += augment(items, args.seed)
    if args.long:
        items += long_augment(items, load_fillers(DATA / LONG_FILLERS), args.seed, chains=args.chains)
    if args.calm_aug:
        items += calm_augment(items, args.seed, args.calm_aug)
    items = with_extra(items, [i for f in args.extra for i in load_lines(f)], args.card_times)
    print(f"training on {len(items)} lines, seed {args.seed}")
    init = dict(np.load(args.init)) if args.init else None
    adapter = train(args.base, items, seed=args.seed, epochs=args.epochs, init=init, lr=args.lr)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    with args.out.open("wb") as f:
        np.savez(f, **adapter)
    print(f"wrote {args.out} sha256 {crisis_model.sha256_of(args.out)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
