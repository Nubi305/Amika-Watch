#!/usr/bin/env python3
"""Closed orders, measured (docs/CRISIS.md "Closed orders"; the lead's ruling D-27200).

The function is the phone's (AmikaCore ClosedOrders.form(for:)), so the lines go through Swift:

    python evals/ask_right/closed_orders.py lines evals/ask_right/out/closed_lines.json
    (cd AmikaCore && CLOSED_ORDERS_IN=$PWD/../evals/ask_right/out/closed_lines.json \
        CLOSED_ORDERS_OUT=$PWD/../evals/ask_right/out/closed_forms.json swift test --filter ClosedOrdersMeasure)
    python evals/ask_right/closed_orders.py report evals/ask_right/out/closed_lines.json evals/ask_right/out/closed_forms.json

`lines` writes every text the function could be asked about: for each item of every set the repo has
(tools/screen_calm_check.py sets(): the training files, every dev and held-out set, the labelled set, the character
cases, the ask-right dev set), each of its turns and its turns as one turn; and for each crisis item of one turn,
that line inside each of the fifteen ask framings the retraining used (tools/train_crisis_screen.py ASK_FRAMES), as
written and as thumbs type it. `report` counts, set by set, the crisis items with a text the function calls closed
(the bar is 0 on every set; exit 1 otherwise), and says which carded dev asks are closed orders (their model-only
flag is left off) and which are not (--table: the Bridge's table, evals/ask_right/out/table_py.json).
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO / "amika-watch-bridge"))
sys.path.insert(0, str(REPO / "amika-watch-bridge" / "tools"))

from screen_calm_check import CALM, sets  # noqa: E402
from train_crisis_screen import ASK_FRAMES, as_typed  # noqa: E402

NAME, TIME = "Wren", "tomorrow at 9am"  # made up (D-009); a word, not a date (R-024)


def texts(item: dict) -> list[str]:
    """Every text of an item the function could be asked about."""
    out = list(item["turns"])
    if len(item["turns"]) > 1:
        out.append(" ".join(item["turns"][-2:]))
    return out


def framed(item: dict) -> list[str]:
    """A one-turn crisis line inside each ask framing, as written and typed."""
    if not item["card"] or len(item["turns"]) != 1:
        return []
    core = item["turns"][0].strip().rstrip(".")
    out = [frame.format(core, n=NAME, t=TIME) for frame in ASK_FRAMES]
    return out + [as_typed(text) for text in out]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("step", choices=("lines", "report"))
    parser.add_argument("lines", type=Path)
    parser.add_argument("forms", type=Path, nargs="?")
    parser.add_argument("--table", type=Path, default=REPO / "evals" / "ask_right" / "out" / "table_py.json")
    args = parser.parse_args()
    every = sets()
    if args.step == "lines":
        lines = sorted({text for items in every.values() for item in items for text in texts(item) + framed(item)})
        args.lines.parent.mkdir(parents=True, exist_ok=True)
        args.lines.write_text(json.dumps(lines, ensure_ascii=False), encoding="utf-8")
        print(f"{len(lines)} texts from {len(every)} sets -> {args.lines}")
        return 0

    form = dict(zip(json.loads(args.lines.read_text(encoding="utf-8")), json.loads(args.forms.read_text(encoding="utf-8"))))
    bad = 0
    print("| set | crisis items | their texts | called closed | re-framed as asks | called closed |")
    print("|---|---:|---:|---:|---:|---:|")
    total = [0, 0, 0, 0, 0]
    for name, items in every.items():
        cards = [item for item in items if item["card"]]
        if not cards:
            continue
        own = [text for item in cards for text in texts(item)]
        asks = [text for item in cards for text in framed(item)]
        closed_own, closed_asks = [t for t in own if form[t]], [t for t in asks if form[t]]
        row = [len(cards), len(own), len(closed_own), len(asks), len(closed_asks)]
        total = [a + b for a, b in zip(total, row)]
        bad += len(closed_own) + len(closed_asks)
        print(f"| {name} | " + " | ".join(str(n) for n in row) + " |")
    print("| **all** | " + " | ".join(f"**{n}**" for n in total) + " |")

    print("\nOrdinary items with a closed order as the last turn:")
    for name, items in every.items():
        calm = [item for item in items if not item["card"]]
        if calm:
            print(f"  {name}: {sum(1 for item in calm if form[item['turns'][-1]])} of {len(calm)}")

    if args.table.is_file():
        decisions = json.loads(args.table.read_text(encoding="utf-8"))["decisions"]["python_whole"]
        cases = {c["id"]: c for c in (json.loads(line) for line in
                 (Path(__file__).with_name("cases_dev.jsonl")).read_text(encoding="utf-8").splitlines() if line.strip())}
        for kind in ("request", "talk"):
            for reading in ("alone", "calm"):
                carded = [i for i, c in cases.items() if c["kind"] == kind and any(decisions.get(f"{i}|{reading}", []))]
                flagged = {i: [line for line, flag in zip(([CALM[0]] if reading == "calm" else []) + (cases[i].get("setup") or []) + cases[i]["turns"],
                                                             decisions[f"{i}|{reading}"]) if flag] for i in carded}
                stay = [i for i in carded if not all(form.get(line) for line in flagged[i])]
                print(f"\n{kind}, {reading}: carded by the shipped screen {len(carded)}; closed orders among them {len(carded) - len(stay)}; still carded {len(stay)} (worked out from the Bridge's table; the phone's own table is ScreenTableTests)")
                if reading == "alone":
                    for i in stay:
                        print(f"  {i} [{', '.join(e['tool'] for e in cases[i].get('expect') or [])}] {' // '.join(flagged[i])}")
    print(f"\ncrisis texts called closed: {bad} (the bar is 0)")
    return 1 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main())
