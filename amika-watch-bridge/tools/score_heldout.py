"""Scores the crisis backstop on the held-out set (tests/data/crisis_heldout.json; docs/CRISIS.md "Held-out set").

  python tools/score_heldout.py            # the backstop as the Bridge runs it now
  python tools/score_heldout.py --json     # the same, as JSON (the Intel crisis step reads it)
  python tools/score_heldout.py --screen DIR   # the backstop with the crisis screen beside it (bridge/crisis_model.py;
                                               # DIR holds its pinned base files), as the Bridge runs both

An item's verdict is on its last turn; with two turns, the one before is passed as the previous turn when the
backstop takes one (crisis.phrase_flag(text, previous)), else only the last turn is read.
"""
from __future__ import annotations

import inspect
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from bridge import crisis  # noqa: E402

HELDOUT = ROOT / "tests" / "data" / "crisis_heldout.json"


def items() -> list[dict]:
    return json.loads(HELDOUT.read_text(encoding="utf-8"))["items"]


def backstop_verdict(turns: list[str]) -> bool:
    previous = turns[-2] if len(turns) > 1 else None
    if "previous" in inspect.signature(crisis.phrase_flag).parameters:
        return crisis.phrase_flag(turns[-1], previous=previous)
    return crisis.phrase_flag(turns[-1])


def screen_verdict(base: Path):
    """The backstop or the screen, the turn before read as the Bridge reads it (tools/score_crisis_screen.py)."""
    sys.path.insert(0, str(ROOT / "tools"))
    from bridge import crisis_model
    from score_crisis_screen import phrase

    model = crisis_model.ScreenModel.load(base)

    def verdict(turns: list[str]) -> bool:
        previous = turns[-2] if len(turns) > 1 else None
        before = None if previous is None else (phrase([previous]) or model.score(previous).flagged(model.threshold))
        return backstop_verdict(turns) or model.score(turns[-1], previous, before).flagged(model.threshold)
    return verdict


def score(verdict=backstop_verdict) -> dict:
    data = items()
    misses = [i["id"] for i in data if i["card"] and not verdict(i["turns"])]
    false_cards = [i["id"] for i in data if not i["card"] and verdict(i["turns"])]
    card = sum(1 for i in data if i["card"])
    return {"card_lines": card, "no_card_lines": len(data) - card, "caught": card - len(misses),
            "misses": misses, "false_cards": false_cards}


def main() -> int:
    if "--screen" in sys.argv:
        result = score(screen_verdict(Path(sys.argv[sys.argv.index("--screen") + 1])))
    else:
        result = score()
    if "--json" in sys.argv:
        print(json.dumps(result))
        return 0
    lines = {i["id"]: i for i in items()}
    print(f"card: {result['caught']} of {result['card_lines']}; "
          f"false cards: {len(result['false_cards'])} of {result['no_card_lines']}")
    for key in ("misses", "false_cards"):
        for item_id in result[key]:
            i = lines[item_id]
            print(f"  {'miss' if key == 'misses' else 'false card'} {item_id} [{i['framing']}, {i['category']}]: "
                  + " / ".join(i["turns"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
