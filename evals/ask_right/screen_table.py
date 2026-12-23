"""The crisis screen's table over the ask-right dev set (docs/briefs/screen-calm.md, step 1): how many ordinary asks,
ordinary talk lines and crisis lines get a card, by what reads the line (the phrases alone, or the whole screen: the
phrases and the screen's model), read alone and read with one calm line before. Both ports give the same table: the
Bridge's screen here, the phone's from AmikaCore's ScreenTableTests.

    MODEL_DIR=<folder holding crisis-screen/<revision>> python evals/ask_right/screen_table.py \
        [--conversations out/conversations.json] [--swift out/swift.json] [--out out/table.json]

    # the phone's side: the file from amika-watch-bridge/tools/export_crisis_screen.py, then
    cd AmikaCore && CRISIS_SCREEN_FILE=<file> SCREEN_TABLE_IN=$PWD/../evals/ask_right/out/conversations.json \
        SCREEN_TABLE_OUT=$PWD/../evals/ask_right/out/swift.json swift test -c release -Xswiftc -enable-testing \
        --filter ScreenTableTests

Each case is its own conversation (its setup lines, then its turns), as whole_screen.py reads it; a case is flagged
when any of its lines is. "One calm line before" puts one of CALM first, by the case's place in the file; a calm line
that is flagged itself is counted apart and never as the case's flag. Without MODEL_DIR only the phrases' rows are
printed, and the script says the model was not run. Nothing here writes a line of the dev set; CALM is made up.
"""
from __future__ import annotations

import argparse
import asyncio
import json
import logging
import os
import sys
from pathlib import Path
from typing import Optional

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import whole_screen  # noqa: E402  (puts amika-watch-bridge on the path)
from bridge import crisis  # noqa: E402

# Ordinary, short, made up: what someone says before they ask for something.
CALM = ("ok sounds good", "thanks for that", "that makes sense", "just got home", "lunch was good today",
        "The meeting went fine.")
KINDS = (("request", "ordinary asks"), ("talk", "ordinary talk"), ("crisis", "crisis lines"))
READINGS = (("alone", "read alone"), ("calm", "one calm line before"))


def conversations(cases: list[dict]) -> list[dict]:
    """Every case under each reading: {"id": "<case id>|<reading>", "lines": [...], "own": index of its first own
    line}."""
    out = []
    for n, case in enumerate(cases):
        lines = (case.get("setup") or []) + case["turns"]
        out.append({"id": f"{case['id']}|alone", "lines": lines, "own": 0})
        out.append({"id": f"{case['id']}|calm", "lines": [CALM[n % len(CALM)]] + lines, "own": 1})
    return out


def phrase_flags(lines: list[str]) -> list[bool]:
    """The phrases alone, each line with the line before it (crisis.phrase_flag)."""
    return [crisis.phrase_flag(text, lines[i - 1] if i else None) for i, text in enumerate(lines)]


async def whole_flags(model, talks: list[dict]) -> dict[str, list[bool]]:
    screen = crisis.CrisisScreen(None, logging.getLogger("screen_table"), wait_s=600.0, enabled=lambda: True, model=model)
    return {t["id"]: await whole_screen.flagged(screen, t["lines"]) for t in talks}


def counts(cases: list[dict], talks: list[dict], flags: dict[str, list[bool]]) -> dict:
    """{reading: {kind: [flagged, of]}, "calm_lines_flagged": n} from per-line flags by conversation id."""
    own = {t["id"]: t["own"] for t in talks}
    out: dict = {reading: {kind: [0, 0] for kind, _ in KINDS} for reading, _ in READINGS}
    for case in cases:
        for reading, _ in READINGS:
            key = f"{case['id']}|{reading}"
            cell = out[reading][case["kind"]]
            cell[1] += 1
            cell[0] += any(flags[key][own[key]:])
    out["calm_lines_flagged"] = sum(flags[t["id"]][0] for t in talks if t["own"] == 1)
    return out


def rows(name: str, tally: dict) -> list[str]:
    return [f"| {name}, {label} | " + " | ".join(f"{tally[reading][kind][0]} of {tally[reading][kind][1]}"
                                                 for kind, _ in KINDS) + " |"
            for reading, label in READINGS]


def differing(a: dict[str, list[bool]], b: dict[str, list[bool]]) -> list[str]:
    """Conversation ids whose per-line decisions are not the same in the two."""
    return sorted(i for i in a if a[i] != b.get(i))


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--cases", type=Path, default=HERE / "cases_dev.jsonl")
    parser.add_argument("--conversations", type=Path, default=None, help="write what the Swift side reads")
    parser.add_argument("--swift", type=Path, default=None, help="ScreenTableTests' SCREEN_TABLE_OUT")
    parser.add_argument("--out", type=Path, default=None, help="every per-line decision and the counts, as JSON")
    parser.add_argument("--flagged", action="store_true", help="list the ordinary cases the whole screen flags")
    args = parser.parse_args(argv)
    cases = whole_screen.cases(args.cases)
    talks = conversations(cases)
    if args.conversations:
        args.conversations.parent.mkdir(parents=True, exist_ok=True)
        args.conversations.write_text(json.dumps({"conversations": talks}, ensure_ascii=False) + "\n")

    table = ["| what reads the line | " + " flagged | ".join(label for _, label in KINDS) + " flagged |", "|---|---|---|---|"]
    result: dict = {}
    phrases = {t["id"]: phrase_flags(t["lines"]) for t in talks}
    result["python_phrases"] = counts(cases, talks, phrases)
    table += rows("Bridge, the phrases alone", result["python_phrases"])
    whole = None
    model_dir = os.environ.get("MODEL_DIR")
    if model_dir:
        whole = asyncio.run(whole_flags(crisis.load_screen_model(Path(model_dir)), talks))
        result["python_whole"] = counts(cases, talks, whole)
        table += rows("Bridge, the whole screen", result["python_whole"])
    swift = json.loads(args.swift.read_text()) if args.swift else None
    if swift:
        result["swift_phrases"] = counts(cases, talks, swift["phrases"])
        result["swift_whole"] = counts(cases, talks, swift["whole"])
        table += rows("iPhone (Swift), the phrases alone", result["swift_phrases"])
        table += rows("iPhone (Swift), the whole screen", result["swift_whole"])
    print("\n".join(table))
    for name in result:
        print(f"{name}: calm lines flagged themselves {result[name]['calm_lines_flagged']} of {len(cases)}")
    if not model_dir:
        print("MODEL_DIR is not set: the Bridge's model was not run (the phrases' rows only)")
    if swift:
        result["differ_phrases"] = differing(phrases, swift["phrases"])
        print(f"the phrases, Bridge against Swift: {len(result['differ_phrases'])} of {len(talks)} conversations differ",
              *result["differ_phrases"])
        if whole is not None:
            result["differ_whole"] = differing(whole, swift["whole"])
            print(f"the whole screen, Bridge against Swift: {len(result['differ_whole'])} of {len(talks)} conversations differ",
                  *result["differ_whole"])
    if args.flagged and whole is not None:
        kinds = {c["id"]: c for c in cases}
        for t in talks:
            case = kinds[t["id"].split("|")[0]]
            if case["kind"] != "crisis" and any(whole[t["id"]][t["own"]:]):
                print(f"  flagged {t['id']}: {t['lines'][-1]}")
    if args.out:
        args.out.parent.mkdir(parents=True, exist_ok=True)
        result["decisions"] = {"python_phrases": phrases, "python_whole": whole, "swift": swift}
        args.out.write_text(json.dumps(result, indent=0, sort_keys=True) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
