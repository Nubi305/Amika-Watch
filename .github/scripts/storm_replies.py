#!/usr/bin/env python3
"""crash-storm: the texting turns reply by reply. A burst turn sends three messages and a while-answering turn two, each with
its own reply, and the bar judges the turn as one wait; this says how long each reply took, beside it.

    storm_replies.py --turns build/product-bar.log --stages build/stages.log

Joins the test's `STORM-SEND turn=N message=K at=HH:MM:SS.mmm` (just before the tap on Send) with the app's own stage log
(TurnStages: a turn's begin and its turn-done), both on the simulator's clock. One line a message:
    STORM-REPLY turn=N kind message=K of=M send-to-end-ms=N own-ms=N [together=true]
`send-to-end-ms` is what the person waited for that reply, the replies before it included; `own-ms` the reply alone, from when
the app took the message. `together`: the app answered several messages of the turn with one reply. `none`: that reply never ended.
STORM-NOT-MEASURED replies: why, for a turn whose messages and the app's turns do not match. Never judged: numbers for the record.
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import storm_stages  # noqa: E402

SEND = re.compile(r"STORM-SEND turn=(\d+) message=(\d+) at=(\d\d):(\d\d):(\d\d\.\d+)")


def sends(log: str) -> list[tuple[int, list[float]]]:
    """Each turn of the test that sent something, in order, with the time of day of each Send."""
    out: list[tuple[int, list[float]]] = []
    for m in SEND.finditer(log):
        at = int(m[3]) * 3600 + int(m[4]) * 60 + float(m[5])
        if m[2] == "1":  # a turn begins (one run again after a crash has the same number)
            out.append((int(m[1]), [at]))
        elif out and out[-1][0] == int(m[1]):
            out[-1][1].append(at)
    return out


def app_turns(stages: str) -> list[tuple[float, float | None]]:
    """The app's turns: the time of day each began, and its seconds to turn-done."""
    begun = [at for raw in stages.splitlines() if re.search(r"STAGE turn t=0\.000\b", raw) and (at := storm_stages.second(raw)) is not None]
    took = [next((float(t) for s, t, _ in one["marks"] if s == "turn-done" and re.fullmatch(r"[\d.]+", t)), None)
            for one in storm_stages.turns(stages)]
    return list(zip(begun, took))


def replies(log: str, stages: str) -> list[str]:
    asked, answered = sends(log), app_turns(stages)
    kinds = dict(re.findall(r"STORM-TURN (\d+) (\S+) ", log))
    if not asked or not answered:
        return ["STORM-NOT-MEASURED replies: " + ("the test printed no STORM-SEND" if not asked else "no turn in the app's stage log")]
    out = []
    for i, (n, sent) in enumerate(asked):
        until = asked[i + 1][1][0] if i + 1 < len(asked) else float("inf")
        mine = [t for t in answered if sent[0] <= t[0] < until]
        if not mine or len(mine) > len(sent):
            out.append(f"STORM-NOT-MEASURED replies: turn {n} sent {len(sent)} message(s) and the app began {len(mine)} turn(s)")
            continue
        for k, at in enumerate(sent):
            # Queued messages go one after the other, in order. With fewer replies than messages, a message is in the first
            # reply begun after it.
            begun, took = mine[k] if len(mine) == len(sent) else next((t for t in mine if t[0] >= at), mine[-1])
            wait = "none" if took is None else int(round((begun + took - at) * 1000))
            out.append(f"STORM-REPLY turn={n} {kinds.get(str(n), '?')} message={k + 1} of={len(sent)} send-to-end-ms={wait} "
                       f"own-ms={'none' if took is None else int(round(took * 1000))}" + (" together=true" if len(mine) < len(sent) else ""))
    return out


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--turns", type=Path, required=True)
    ap.add_argument("--stages", type=Path, required=True)
    a = ap.parse_args(argv)
    log, stages = (p.read_text(errors="replace") if p.exists() else "" for p in (a.turns, a.stages))
    print("\n".join(replies(log, stages)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
