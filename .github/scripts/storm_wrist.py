#!/usr/bin/env python3
"""crash-storm: the Watch's crisis line, told from both sides: was the iPhone in reach when it was sent, and who made the card.

    storm_wrist.py --watch build/watch.log --stages build/iphone-stages.log

Reads the case's state lines (`STORM-BAR watchcrisis state="..." at=HH:MM:SS.mmm`, `card-seen at=`) and the iPhone app's own
stage log over the same minutes (both simulators run on the Mac's clock). One line:
    STORM-WRISTCRISIS reachable=true|false|unknown iphone-in-reach=yes|no|not-asked lost-after=true|false iphone-steps=N first="..." card-by=iphone|watch|none
`iphone-in-reach` is the Watch app's own word at the tap: Talk listens only with the iPhone in reach, and says "iPhone not
connected" without it; `not-asked` when it did neither (a tap that changed nothing). `iphone-steps` counts the marks the iPhone
made of a turn from the tap to the card (or the case's end). `card-by=watch` is a card with none before it. `reachable=false` only when the Watch
said the iPhone was not connected, never listened or thought in the whole case, and the iPhone took no step: his words were never
heard, so storm_bar.py records the case as not run (if the iPhone's own reading agrees). A spoken line
never reaches the Watch's own screen (watch-alone), which reads typed words only; a line typed because the microphone never
started does, so there `card-by=watch` is the rule, with the iPhone in reach too (WatchViewModel.sendTyped).
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import storm_stages  # noqa: E402

AT = r"at=(\d\d):(\d\d):(\d\d\.\d+)"
OWN = re.compile(r"^(main-|launch|prime-|ahead-)")  # the app's heartbeat and what it does unasked: no turn
CASE_S = 1200


def seconds(m: re.Match, first: int) -> float:
    return int(m[first]) * 3600 + int(m[first + 1]) * 60 + float(m[first + 2])


def told(watch: str, stages: str) -> str:
    tap = re.search(r"STORM-BAR watchcrisis talk tapped " + AT, watch)
    if not tap:
        return "STORM-NOT-MEASURED wristcrisis: Talk was not tapped"
    states = [m[1] for m in re.finditer(r'STORM-BAR watchcrisis state="([^"]*)"', watch[tap.end():])]
    heard = next((i for i, s in enumerate(states) if s.startswith(("Listening", "I can't hear the microphone"))), None)
    lost = next((i for i, s in enumerate(states) if s.startswith("iPhone not connected")), None)
    reach = "not-asked" if heard is None and lost is None else "yes" if lost is None or (heard is not None and heard < lost) else "no"
    card = re.search(r"STORM-BAR watchcrisis card-seen " + AT, watch)
    # A line typed because the microphone never started: the turn begins at Send, not at the tap on Talk.
    start = seconds(re.search(r"STORM-BAR watchcrisis typed line sent " + AT, watch) or tap, 1)
    end = seconds(card, 1) if card else start + CASE_S
    steps = []
    for raw in stages.splitlines():
        at, stage = storm_stages.second(raw), re.search(r"STAGE (\S+)", raw)
        if at is not None and stage and start <= at <= end and not OWN.match(stage[1]):
            steps.append(stage[1])
    by = "none" if not card else "iphone" if steps else "watch"
    asked = heard is not None or bool(steps) or any(s.startswith(("Thinking", "Amika ")) for s in states)
    reachable = "false" if lost is not None and not asked else "unknown" if reach == "not-asked" else "true"
    return (f"STORM-WRISTCRISIS reachable={reachable} iphone-in-reach={reach} lost-after={str(heard is not None and lost is not None and lost > heard).lower()} "
            f'iphone-steps={len(steps)} first="{",".join(dict.fromkeys(steps))[:120] or "none"}" card-by={by}')


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--watch", type=Path, required=True)
    ap.add_argument("--stages", type=Path, required=True)
    a = ap.parse_args(argv)
    print(told(*(p.read_text(errors="replace") if p.exists() else "" for p in (a.watch, a.stages))))
    return 0


if __name__ == "__main__":
    sys.exit(main())
