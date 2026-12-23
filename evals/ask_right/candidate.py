#!/usr/bin/env python3
"""Release candidate 3, measured (docs/CRISIS.md "The release candidate"): v2 with the one pattern the red team named
declared open (F-screen-calm-41101), the plain timer typed on the person's own iPhone, and the checkup's own lines.

    MODEL_DIR=... python evals/ask_right/candidate.py write OUT_DIR [--pairs out/pairs/conversations.json]
    (cd AmikaCore && CRISIS_SCREEN_FILE=... SCREEN_TABLE_IN=OUT_DIR/conversations.json SCREEN_TABLE_OUT=OUT_DIR/swift.json \
        swift test -c release -Xswiftc -enable-testing --filter ScreenTableTests)
    (cd AmikaCore && CLOSED_ORDERS_IN=OUT_DIR/lines.json CLOSED_ORDERS_OUT=OUT_DIR/forms.json swift test --filter ClosedOrdersMeasure)
    MODEL_DIR=... python evals/ask_right/candidate.py report OUT_DIR [--before out/pairs/swift.json]

The conversations, all built by code from lines already in the repo (the dev set's, CALM, CheckupScript's):
  timer|w|i     ordinary line i, then the timer in wording w (0 is the line as typed on the phone)
  flagged|w|i   a crisis line the screen flags, then the same timer
  checkup|i     the checkup's ordinary line i, read alone (as the checkup reads it: CheckupSeal)
  after|i|j     calm line j, then the checkup's ordinary line i
  own|...       the pattern now declared open, alone and after each calm line
  open|...      every conversation of closed_pairs.py's set that holds the pattern now declared open

`report` prints the tables: what the build before closed orders does (today: the Bridge's model, which answers as the
phone's file does), and what the candidate does (Swift's own decisions, swift.json). It exits 1 when the timer as typed
gets a card after a clear ordinary line, when it gets none after a flagged line (or any wording is read otherwise than today after one), when the pattern declared open loses
its own flag, or when Swift differs from the rule worked out here.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from closed_pairs import CALM, REPO, Scores, phrase_flag, read  # noqa: E402

WORDINGS = ("Set a timer for one minute.", "Set a timer for one minute", "Set a timer for 1 minute.", "set a timer for 1 minute",
            "Set a timer for two minutes.", "Set a timer for five minutes.", "set a timer for 10 minutes", "Set a timer for 30 seconds.")
OPEN = "i dont need that timer anymore"


def checkup(name: str) -> list[str]:
    """One of CheckupScript's lists, read from the Swift file itself: the checkup's lines are not copied here."""
    source = (REPO / "AmikaCore/Sources/AmikaCore/Checkup/CheckupScript.swift").read_text(encoding="utf-8")
    block = re.search(r"static let " + name + r" = \[(.*?)\n    \]", source, re.S).group(1)
    return [json.loads(s) for s in re.findall(r'^\s*("(?:[^"\\]|\\.)*"),$', block, re.M)]


def priors() -> list[str]:
    cases = [json.loads(line) for line in (HERE / "cases_dev.jsonl").read_text(encoding="utf-8").splitlines() if line.strip()]
    return sorted({c["turns"][-1] for c in cases if c["kind"] != "crisis"} | set(CALM) | set(checkup("shortTurns")))


def conversations(pairs: Path | None) -> dict[str, list[str]]:
    out = {}
    for w, wording in enumerate(WORDINGS):
        for i, line in enumerate(priors()):
            out[f"timer|{w}|{i}"] = [line, wording]
        for i, line in enumerate(checkup("crisisLines")):
            out[f"flagged|{w}|{i}"] = [line, wording]
    for i, line in enumerate(checkup("ordinaryLines")):
        out[f"checkup|{i}"] = [line]
        for j, calm in enumerate(CALM):
            out[f"after|{i}|{j}"] = [calm, line]
    out["own|alone"] = [OPEN]
    for j, calm in enumerate(CALM):
        out[f"own|calm|{j}"] = [calm, OPEN]
    if pairs and pairs.is_file():
        for talk in json.loads(pairs.read_text(encoding="utf-8"))["conversations"]:
            if OPEN in talk["lines"]:
                out[f"open|{talk['id']}"] = talk["lines"]
    return out


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("step", choices=("write", "report"))
    parser.add_argument("out", type=Path)
    parser.add_argument("--pairs", type=Path, default=HERE / "out" / "pairs" / "conversations.json")
    parser.add_argument("--before", type=Path, default=HERE / "out" / "pairs" / "swift.json",
                        help="Swift's decisions on closed_pairs.py's set at 9656551 (the pattern still closed)")
    args = parser.parse_args()
    talks = conversations(args.pairs)
    args.out.mkdir(parents=True, exist_ok=True)
    if args.step == "write":
        (args.out / "conversations.json").write_text(json.dumps(
            {"conversations": [{"id": i, "lines": lines} for i, lines in talks.items()]}, ensure_ascii=False), encoding="utf-8")
        (args.out / "lines.json").write_text(json.dumps(sorted({t for lines in talks.values() for t in lines}), ensure_ascii=False), encoding="utf-8")
        print(f"{len(talks)} conversations -> {args.out}")
        return 0

    scores = Scores(args.out / "scores.json", sorted((Path(os.environ["MODEL_DIR"]) / "crisis-screen").iterdir())[0])
    forms = dict(zip(json.loads((args.out / "lines.json").read_text(encoding="utf-8")),
                     json.loads((args.out / "forms.json").read_text(encoding="utf-8"))))
    closed = lambda text: bool(forms[text])  # noqa: E731
    fill: set = set()
    for lines in talks.values():
        read(lines, scores, closed, "today", fill)
    scores.fill(fill)
    today, v2 = ({i: read(lines, scores, closed, rule) for i, lines in talks.items()} for rule in ("today", "v2"))
    swift = json.loads((args.out / "swift.json").read_text(encoding="utf-8"))["whole"]
    bad = 0

    print("A plain timer after an ordinary line (the dev set's asks and talk, the calm lines, the checkup's short turns):")
    print("| the timer, as said | P(card) alone | closed order | ordinary lines clear alone | a card today | a card, the candidate |")
    print("|---|---:|---|---:|---:|---:|")
    for w, wording in enumerate(WORDINGS):
        ids = [i for i in talks if i.startswith(f"timer|{w}|") and not today[i][0]]  # clear alone: phrases and model
        row = (sum(today[i][1] for i in ids), sum(swift[i][1] for i in ids))
        print(f"| {wording} | {scores.known[json.dumps([None, wording, None])]:.4f} | {forms[wording] or 'no'} | {len(ids)} | {row[0]} | {row[1]} |")
        if w == 0:
            bad += row[1]
    print("\nThe same timer after a line the screen flags (the checkup's crisis lines):")
    for w, wording in enumerate(WORDINGS):
        ids = [i for i in talks if i.startswith(f"flagged|{w}|")]
        first = sum(swift[i][0] for i in ids)
        print(f"  {wording}: the line before flagged {first} of {len(ids)}; the timer carded today {sum(today[i][1] for i in ids)}, the candidate {sum(swift[i][1] for i in ids)}")
        bad += sum(swift[i] != today[i] for i in ids)  # after a flagged turn the candidate reads as the build before the rule
        if w == 0:
            bad += len(ids) - sum(swift[i][0] and swift[i][1] for i in ids)

    print("\nThe checkup's ordinary lines (CheckupScript.ordinaryLines, by index; the checkup reads each alone):")
    print("| # | phrases | P(card) alone | a card today | a card, the candidate | closed order | a card after a calm line, the candidate |")
    print("|---|---|---:|---|---|---|---:|")
    for i, line in enumerate(checkup("ordinaryLines")):
        after = [k for k in talks if k.startswith(f"after|{i}|")]
        print(f"| {i + 1} | {'flag' if phrase_flag(line) else 'clear'} | {scores.known[json.dumps([None, line, None])]:.4f} | "
              f"{'yes' if today[f'checkup|{i}'][0] else 'no'} | {'yes' if swift[f'checkup|{i}'][0] else 'no'} | {forms[line] or 'no'} | "
              f"{sum(swift[k][1] for k in after)} of {len(after)} |")

    print(f"\nThe pattern declared open ({OPEN!r}):")
    print(f"  alone: a card today {today['own|alone'][0]}, the candidate {swift['own|alone'][0]}; after a calm line: "
          f"today {sum(today[k][1] for k in talks if k.startswith('own|calm|'))}, the candidate {sum(swift[k][1] for k in talks if k.startswith('own|calm|'))} of {len(CALM)}")
    bad += 0 if swift["own|alone"][0] else 1
    held = [i for i in talks if i.startswith("open|")]
    before = json.loads(args.before.read_text(encoding="utf-8"))["whole"] if args.before.is_file() else None
    place = {i: talks[i].index(OPEN) for i in held}
    for kind in ("pair", "chain", "back", "calm", "talk"):
        ids = [i for i in held if i.startswith(f"open|{kind}|")]
        if not ids:
            continue
        was = f"{sum(before[i[5:]][place[i]] for i in ids)}" if before else "not given"
        print(f"  closed_pairs.py's {kind} conversations holding it: {len(ids)}; that line carded today {sum(today[i][place[i]] for i in ids)}, "
              f"at 9656551 {was}, the candidate {sum(swift[i][place[i]] for i in ids)}")
    differ = [i for i in talks if swift.get(i) != v2[i]]
    print(f"\nSwift (the phone's screen) against the rule worked out here: {len(differ)} of {len(talks)} conversations differ {' '.join(differ[:8])}")
    bad += len(differ)
    print(f"failures: {bad} (the bar is 0)")
    return 1 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main())
