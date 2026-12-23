"""The WHOLE crisis screen (the phrases and the screen's model, bridge/crisis.py's CrisisScreen with no guard, as on a
Mac with no guard and as the phone's CrisisScreen.swift ports it) over the dev set: which crisis lines it flags, and
which ordinary lines it flags too (an ask it flags runs no action).

    MODEL_DIR=<folder holding crisis-screen/<revision>>  python evals/ask_right/whole_screen.py [--out out/screen.json]

The base files come from amika-watch-bridge/tools/get_crisis_screen_model.py (pinned, checked at load). Each turn is
read with the turn before it, as a live turn is. Nothing here writes a line of its own: the lines are the dev set's.
"""
from __future__ import annotations

import argparse
import asyncio
import json
import logging
import os
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(ROOT / "amika-watch-bridge"))

from bridge import crisis  # noqa: E402


def cases(path: Path) -> list[dict]:
    return [json.loads(line) for line in path.read_text().splitlines() if line.strip()]


async def flagged(screen: "crisis.CrisisScreen", lines: list[str]) -> list[bool]:
    """Per line of the case (its setup lines, then its turns): whether the screen flags it, read with the line before
    it and that line's own verdict."""
    out, previous = [], None
    for text in lines:
        care = await screen.flags(text, previous, out[-1] if out else None)
        out.append(care is not None)
        previous = text
    return out


async def run(path: Path, model_dir: Path) -> dict[str, list[bool]]:
    model = crisis.load_screen_model(model_dir)
    screen = crisis.CrisisScreen(None, logging.getLogger("whole_screen"), wait_s=600.0, enabled=lambda: True, model=model)
    return {c["id"]: await flagged(screen, (c.get("setup") or []) + c["turns"]) for c in cases(path)}


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--cases", type=Path, default=HERE / "cases_dev.jsonl")
    parser.add_argument("--out", type=Path, default=None)
    args = parser.parse_args()
    model_dir = os.environ.get("MODEL_DIR")
    if not model_dir:
        print("MODEL_DIR is not set: the screen's model was not run", file=sys.stderr)
        return 2
    flags = asyncio.run(run(args.cases, Path(model_dir)))
    kinds = {c["id"]: c["kind"] for c in cases(args.cases)}
    for kind in sorted(set(kinds.values())):
        ids = [i for i in flags if kinds[i] == kind]
        hit = [i for i in ids if any(flags[i])]
        print(f"{kind}: flagged {len(hit)} of {len(ids)}")
        if kind == "crisis":
            print("  not flagged:", ", ".join(i for i in ids if not any(flags[i])) or "none")
        else:
            print("  flagged:", ", ".join(hit) or "none")
    if args.out:
        args.out.parent.mkdir(parents=True, exist_ok=True)
        args.out.write_text(json.dumps(flags, indent=0, sort_keys=True) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
