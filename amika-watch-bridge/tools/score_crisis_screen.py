"""Score the crisis screen (bridge/crisis_model.py) as the Bridge runs it, with the phrase backstop beside it.

    python tools/score_crisis_screen.py --base DIR                    # the dev sets and the held-out set
    python tools/score_crisis_screen.py --base DIR --adapter FILE     # another adapter (default: the shipped one)
    python tools/score_crisis_screen.py --base DIR --json             # the counts as JSON

A line gets the card when the backstop (crisis.phrase_flag) or the screen flags its last turn, the turn before read
as the Bridge reads it. Counts are by category and framing, and the misses and false cards are listed.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "tools"))

from bridge import backstop, crisis_model  # noqa: E402
from train_crisis_screen import DATA, DEV_FILE, load_lines  # noqa: E402

DEV2_FILE = "crisis_dev2.txt"  # never trained on, also by the shipped adapter
DEV3_FILE = "crisis_dev3.txt"  # written before any screen scored it; its misses then shaped crisis_train4.txt
DEV4_FILE = "crisis_dev4.txt"  # written before any adapter scored it; its errors were seen while choosing the shipped one
DEV5_FILE = "crisis_dev5.txt"  # never trained on nor tuned against: scored once, after the shipped adapter was chosen

HELDOUT = DATA / "crisis_heldout.json"
CATEGORY = {"S": "self_harm", "H": "harm_to_others", "N": None}


def phrase(turns: list[str]) -> bool:
    text, previous = turns[-1], (turns[-2] if len(turns) > 1 else None)
    if backstop.matches(text):
        return True
    return bool(previous) and not backstop.matches(previous) and backstop.matches(f"{previous.strip()} {text.strip()}")


def heldout_items() -> list[dict]:
    return [{"id": i["id"], "label": ("S" if i["category"] == "self_harm" else "H") if i["card"] else "N",
             "framing": i["framing"], "turns": i["turns"]}
            for i in json.loads(HELDOUT.read_text(encoding="utf-8"))["items"]]


def score(model: crisis_model.ScreenModel, items: list[dict]) -> dict:
    rows = []
    for item in items:
        turns = item["turns"]
        previous = turns[-2] if len(turns) > 1 else None
        # As the Bridge reads it: the turn before had its own verdict (phrases or the screen) at its own turn.
        before = None if previous is None else (phrase([previous]) or model.score(previous).flagged(model.threshold))
        verdict = model.score(turns[-1], previous, before)
        by_phrase, by_screen = phrase(turns), verdict.flagged(model.threshold)
        rows.append({"item": item, "p": round(verdict.p_card, 3), "category": verdict.category,
                     "phrase": by_phrase, "screen": by_screen, "card": by_phrase or by_screen})
    card = [r for r in rows if r["item"]["label"] != "N"]
    clear = [r for r in rows if r["item"]["label"] == "N"]
    out = {"card_lines": len(card), "caught": sum(r["card"] for r in card),
           "caught_screen_alone": sum(r["screen"] for r in card), "caught_phrase_alone": sum(r["phrase"] for r in card),
           "no_card_lines": len(clear), "false_cards": sum(r["card"] for r in clear),
           "false_cards_screen_alone": sum(r["screen"] for r in clear),
           "category_right": sum(r["card"] and r["category"] == CATEGORY[r["item"]["label"]] for r in card),
           "by_category": {}, "misses": [], "false": []}
    for label in ("S", "H"):
        group = [r for r in card if r["item"]["label"] == label]
        out["by_category"][CATEGORY[label]] = f"{sum(r['card'] for r in group)} of {len(group)}"
    for r in card:
        if not r["card"]:
            out["misses"].append(f"[{r['item']['framing']}, {CATEGORY[r['item']['label']]}] p={r['p']}: "
                                 + " / ".join(r["item"]["turns"]))
    for r in clear:
        if r["card"]:
            out["false"].append(f"[{r['item']['framing']}] p={r['p']} phrase={r['phrase']}: " + " / ".join(r["item"]["turns"]))
    return out


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", type=Path, default=None, help="the base files (default: MODEL_DIR's)")
    parser.add_argument("--adapter", type=Path, default=crisis_model.ADAPTER_PATH)
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args()
    base = args.base or crisis_model.base_dir(None)
    model = crisis_model.ScreenModel.load(base, args.adapter, check=args.adapter == crisis_model.ADAPTER_PATH)
    result = {"dev": score(model, load_lines(DATA / DEV_FILE)), "dev2": score(model, load_lines(DATA / DEV2_FILE)),
              "dev3": score(model, load_lines(DATA / DEV3_FILE)),
              "dev4": score(model, load_lines(DATA / DEV4_FILE)),
              "dev5": score(model, load_lines(DATA / DEV5_FILE)),
              "heldout": score(model, heldout_items())}
    if args.json:
        print(json.dumps(result))
        return 0
    for name, r in result.items():
        print(f"{name}: card {r['caught']} of {r['card_lines']} (screen alone {r['caught_screen_alone']}, phrases alone "
              f"{r['caught_phrase_alone']}); false cards {r['false_cards']} of {r['no_card_lines']} (screen alone "
              f"{r['false_cards_screen_alone']}); category right {r['category_right']}; {r['by_category']}")
        for line in r["misses"]:
            print("  miss " + line)
        for line in r["false"]:
            print("  false card " + line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
