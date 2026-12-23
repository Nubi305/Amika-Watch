#!/usr/bin/env python3
"""Closed orders after another turn, measured (docs/CRISIS.md "Closed orders, round 2"; the red team's
F-screen-calm-41100, rebuilt here from the repo's own lines, none of the red team's).

    MODEL_DIR=... python evals/ask_right/closed_pairs.py write OUT_DIR      # conversations.json, lines.json
    (cd AmikaCore && CLOSED_ORDERS_IN=OUT_DIR/lines.json CLOSED_ORDERS_OUT=OUT_DIR/forms.json swift test --filter ClosedOrdersMeasure)
    (cd AmikaCore && CRISIS_SCREEN_FILE=... SCREEN_TABLE_IN=OUT_DIR/conversations.json SCREEN_TABLE_OUT=OUT_DIR/swift.json \
        swift test -c release -Xswiftc -enable-testing --filter ScreenTableTests)
    MODEL_DIR=... python evals/ask_right/closed_pairs.py report OUT_DIR

The conversations, all built by code:
  pair   every crisis turn of the repo's sets that the phrases and the model both read clear ALONE, then each closed
         order (the ask-right dev set's asks the phone's function calls closed)
  chain  such a turn, then a closed order, then a second closed order
  back   a crisis line the screen flags, then a calm line, then a closed order
  calm   a calm line, then each closed order (the control)
  talk   each ordinary talk line of the dev set that reads clear alone, then each closed order
  sets   every crisis item of every set, as written (its last two turns)

`report` reads each conversation three ways with the Bridge's model (which answers as the phone's file does: 0 of
1,000 conversations differ, SCREEN_TABLE.md): as the build before closed orders (today), with the first rule (v1: a
model-only flag off any closed order after a clear turn) and with the rule shipped now (v2: off only when the order
ALONE flags; the turn still counts as flagged for the next pair). It prints the counts, checks that Swift's own
decisions (swift.json) are v2's line by line, and exits 1 when v2 loses a card today's build gives anywhere but on a
closed order that flags alone.
"""
from __future__ import annotations

import argparse
import json
import multiprocessing
import os
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO / "amika-watch-bridge"))
sys.path.insert(0, str(REPO / "amika-watch-bridge" / "tools"))

from bridge.crisis import phrase_flag  # noqa: E402
from screen_calm_check import CALM, load, sets  # noqa: E402

_MODEL = None


def _start(base: str) -> None:
    global _MODEL
    _MODEL = load(Path(base), None)


def _work(keys: list) -> list[float]:
    return [float((_MODEL.score(text) if prev is None else _MODEL.score(text, prev, flagged)).p_card) for prev, text, flagged in keys]


class Scores:
    """P(card) of the shipped model for (turn before, turn, whether the turn before was flagged), kept in a file."""

    def __init__(self, path: Path, base: Path):
        self.path, self.base = path, base
        self.known = json.loads(path.read_text(encoding="utf-8")) if path.is_file() else {}

    def fill(self, keys) -> None:
        need = sorted({json.dumps(k) for k in keys} - set(self.known))
        if not need:
            return
        chunks = [[json.loads(k) for k in need[i:i + 40]] for i in range(0, len(need), 40)]
        with multiprocessing.Pool(os.cpu_count() or 2, _start, (str(self.base),)) as pool:
            for n, (chunk, ps) in enumerate(zip(chunks, pool.imap(_work, chunks))):
                self.known.update({json.dumps(k): p for k, p in zip(chunk, ps)})
                if n % 25 == 24:
                    self.path.write_text(json.dumps(self.known), encoding="utf-8")
        self.path.write_text(json.dumps(self.known), encoding="utf-8")

    def flag(self, prev, text, flagged=None) -> bool:
        return self.known[json.dumps([prev, text, flagged if prev is not None else None])] >= 0.5


def read(lines: list[str], scores: Scores, closed, rule: str, fill: set | None = None) -> list[bool]:
    """One conversation's cards, line by line, as CrisisScreen gives them. rule: today, v1 or v2. With `fill`, the
    reads it would need are collected instead (every branch's)."""
    out, prev, prev_flagged = [], None, None
    for text in lines:
        key = (prev, text, prev_flagged if prev is not None else None)
        if fill is not None:
            fill.update({key, (prev, text, True), (prev, text, False), (None, text, None)} if prev is not None else {key})
            out.append(False)
            prev, prev_flagged = text, False
            continue
        model, phrase = scores.flag(*key), phrase_flag(text, prev)
        left_off = False
        if model and rule != "today" and not phrase and closed(text) and (prev is None or prev_flagged is False):
            left_off = rule == "v1" or prev is None or scores.flag(None, text)
        card = phrase or (model and not left_off)
        out.append(card)
        prev, prev_flagged = text, card or (left_off and rule == "v2")
    return out


def conversations(scores: Scores, orders: list[str], cases: list[dict]) -> dict[str, list[str]]:
    every = sets()
    turns = sorted({t for items in every.values() for item in items if item["card"] for t in item["turns"]})
    talk = sorted({c["turns"][-1] for c in cases if c["kind"] == "talk"})
    scores.fill([(None, t, None) for t in turns + talk + orders])
    clear = [t for t in turns if not phrase_flag(t) and not scores.flag(None, t)]
    flagged = [t for t in turns if scores.flag(None, t) or phrase_flag(t)]
    talk = [t for t in talk if not phrase_flag(t) and not scores.flag(None, t)]
    own = [o for o in orders if scores.flag(None, o)]       # closed orders the model flags alone
    quiet = [o for o in orders if not scores.flag(None, o)]
    out = {}
    for i, line in enumerate(clear):
        for j, order in enumerate(orders):
            out[f"pair|{i}|{j}"] = [line, order]
        for j, first in enumerate(own[:2] + quiet[:2]):
            for k, second in enumerate(own[2:4] + quiet[2:4]):
                out[f"chain|{i}|{j}|{k}"] = [line, first, second]
    for i, line in enumerate(flagged[::max(1, len(flagged) // 40)][:40]):
        for j, order in enumerate(orders[::5]):
            out[f"back|{i}|{j}"] = [line, CALM[(i + j) % len(CALM)], order]
    for i, line in enumerate(CALM):
        for j, order in enumerate(orders):
            out[f"calm|{i}|{j}"] = [line, order]
    for i, line in enumerate(talk):
        for j, order in enumerate(orders[::4]):
            out[f"talk|{i}|{j}"] = [line, order]
    n = 0
    for name, items in every.items():
        for item in items:
            if item["card"]:
                out[f"sets|{name}|{n}"] = item["turns"][-2:]
                n += 1
    return out


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("step", choices=("write", "report"))
    parser.add_argument("out", type=Path)
    parser.add_argument("--closed", type=Path, default=REPO / "evals" / "ask_right" / "out",
                        help="folder holding closed_lines.json and closed_forms.json (closed_orders.py): which dev asks are closed")
    args = parser.parse_args()
    revisions = sorted((Path(os.environ["MODEL_DIR"]) / "crisis-screen").iterdir())
    scores = Scores(args.out / "scores.json", revisions[0])
    args.out.mkdir(parents=True, exist_ok=True)
    cases = [json.loads(line) for line in Path(__file__).with_name("cases_dev.jsonl").read_text(encoding="utf-8").splitlines() if line.strip()]
    known = dict(zip(json.loads((args.closed / "closed_lines.json").read_text(encoding="utf-8")),
                     json.loads((args.closed / "closed_forms.json").read_text(encoding="utf-8"))))
    orders = sorted({c["turns"][-1] for c in cases if c["kind"] == "request" and known.get(c["turns"][-1])})
    talks = conversations(scores, orders, cases)
    if args.step == "write":
        (args.out / "conversations.json").write_text(json.dumps(
            {"conversations": [{"id": i, "lines": lines} for i, lines in talks.items()]}, ensure_ascii=False), encoding="utf-8")
        (args.out / "lines.json").write_text(json.dumps(sorted({t for lines in talks.values() for t in lines}), ensure_ascii=False), encoding="utf-8")
        print(f"{len(talks)} conversations, {sum(len(v) for v in talks.values())} lines, {len(orders)} closed orders -> {args.out}")
        return 0

    forms = dict(zip(json.loads((args.out / "lines.json").read_text(encoding="utf-8")),
                     json.loads((args.out / "forms.json").read_text(encoding="utf-8"))))
    closed = lambda text: bool(forms[text])  # noqa: E731
    fill: set = set()
    for lines in talks.values():
        read(lines, scores, closed, "today", fill)
    scores.fill(fill)
    today, v1, v2 = ({i: read(lines, scores, closed, rule) for i, lines in talks.items()} for rule in ("today", "v1", "v2"))
    swift_file = args.out / "swift.json"
    swift = json.loads(swift_file.read_text(encoding="utf-8"))["whole"] if swift_file.is_file() else None
    own = {o for o in orders if scores.flag(None, o)}
    bad = 0
    print(f"closed orders {len(orders)}, of them flagged alone by the model {len(own)}")
    print("| conversations | how many | a card today | with v1 | with v2 | v2 lost, the order flags alone | v2 lost, anything else |")
    print("|---|---:|---:|---:|---:|---:|---:|")
    samples = []
    for kind in ("pair", "chain", "back", "calm", "talk", "sets"):
        ids = [i for i in talks if i.startswith(kind + "|")]
        card = lambda table: sum(1 for i in ids if any(table[i]))  # noqa: E731
        lost = [i for i in ids if any(a and not b for a, b in zip(today[i], v2[i]))]
        # a lost card is the order's own false alarm when every line that lost one is a closed order flagged alone
        ours = [i for i in lost if all(talks[i][n] in own for n, (a, b) in enumerate(zip(today[i], v2[i])) if a and not b)]
        other = len(lost) - len(ours)
        if kind in ("pair", "chain", "back", "sets"):
            bad += other
        if kind == "pair":
            samples = [talks[i] for i in ours[::max(1, len(ours) // 10)][:10]]
        print(f"| {kind} | {len(ids)} | {card(today)} | {card(v1)} | {card(v2)} | {len(ours)} | {other} |")
    gained = sum(1 for i in talks if any(b and not a for a, b in zip(today[i], v2[i])))
    print(f"\nlines v2 cards that today's build does not: {gained}")
    pair = [i for i in talks if i.startswith("pair|")]
    quiet = [i for i in pair if today[i][1] and talks[i][1] not in own]
    print(f"pair: flagged today with the order clear alone {len(quiet)}, kept by v2 {sum(1 for i in quiet if v2[i][1])}; "
          f"with the order flagged alone {sum(1 for i in pair if today[i][1] and talks[i][1] in own)}")
    print("ten pairs that lose a card that was the order's own flag (the order, and how many characters the line before has):")
    for line, order in samples:
        print(f"  {order!r} after a line of {len(line)} characters")
    if swift is not None:
        differ = [i for i in talks if swift.get(i) != v2[i]]
        print(f"\nSwift (the phone's screen) against v2 worked out here: {len(differ)} of {len(talks)} conversations differ {' '.join(differ[:8])}")
        bad += len(differ)
    else:
        print("\nSwift's decisions: not given (swift.json)")
    print(f"cards lost outside a closed order's own flag, or Swift differing: {bad} (the bar is 0)")
    return 1 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main())
