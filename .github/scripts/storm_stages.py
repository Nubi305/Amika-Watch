#!/usr/bin/env python3
"""crash-storm: her turns' stages, one line each, from the app's unified log (crash-hunt's TurnStages, which the Release
app writes on the simulator when launched with -AmikaProbeRealTurn: subsystem amika.phone, category stage).

    xcrun simctl spawn "$SIM" log show --last 180m --style compact \
        --predicate 'subsystem == "amika.phone" AND category == "stage"' > build/stages.log
    python3 storm_stages.py build/stages.log

Per turn (each "STAGE turn t=0.000" begins one), in order:
    STORM-STAGES turn=N at=HH:MM:SS path=mind|lite|mind>lite|none marks=K last="<stage> t=<s>" end=<mind-done|...>
        gap-max=<s> marks-list="a,b,c"
`path` is her mind when the turn asked it (mind-request), Lite when Lite answered (lite-route or lite-text), both when
her mind's bound cut it and Lite answered after. `engine-load-s` is her mind's load when this turn waited for it,
`tokens-per-s` how fast she wrote in the app (beside storm_machine.py's number for the bare Mac). `end` is how her mind's part ended (mind-done, mind-error, mind-cut,
engine-load-cut, engine-stopped-in-load) or "none" when it never did. `gap-max` is the longest main-thread gap the
heartbeat logged while the turn ran (STAGE main-gap). Words are never in these lines (TurnStages writes none).
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

LINE = re.compile(r"^\S+ (\d\d:\d\d:\d\d)\S*\s.*?STAGE (\S+) t=(\S+)(?: (.*))?$")
GAP = re.compile(r"STAGE main-gap max=([\d.]+)")
STAMP = re.compile(r"^\S+ (\d\d):(\d\d):(\d\d)\S*\s.*?STAGE ")
MIND_ENDS = ("mind-done", "mind-error", "mind-cut", "engine-load-cut", "engine-stopped-in-load")
TIMES = ("first-token", "shown", "turn-done")  # when she had a word, when it was on screen, when the turn ended
HOLE_S = 60  # the heartbeat writes every 5 s: a longer silence is a lost log, a stopped app or a frozen one
STEPS = ("streamed", "producer-done", "settled", "turn-steps-done")  # PhoneModel, in this order, before turn-done
HEARTBEAT = ("main-gap", "main-beat", "launch")


def turns(text: str) -> list[dict]:
    """The turns in the log, each with its begin time, marks in order and the longest main-thread gap."""
    out: list[dict] = []
    for raw in text.splitlines():
        clock = STAMP.match(raw)
        # Any STAGE line, the heartbeat's too: the app was still writing then. Not the next turn's or launch's first.
        if clock and out and not re.search(r"STAGE (turn t=0\.000|launch)\b", raw):
            out[-1]["wrote"] = int(clock[1]) * 3600 + int(clock[2]) * 60 + int(clock[3])
        g = GAP.search(raw)  # the heartbeat's window: no t= (ReleaseProbe.mainGap)
        if g:
            if out:
                out[-1]["gap"] = max(out[-1]["gap"], float(g[1]))
            continue
        m = LINE.search(raw)
        if not m:
            continue
        at, stage, t, detail = m[1], m[2], m[3], m[4] or ""
        if stage == "turn" and t == "0.000":
            out.append({"at": at, "marks": [], "gap": 0.0, "wrote": 0, "ended": 0})
            continue
        if not out:
            continue
        if stage in HEARTBEAT:
            continue
        out[-1]["marks"].append((stage, t, detail))
        if stage in MIND_ENDS:
            out[-1]["ended"] = out[-1]["wrote"]
    return out


def summary(turn: dict, n: int) -> str:
    names = [s for s, _, _ in turn["marks"]]
    mind = "mind-request" in names
    lite = any(s in names for s in ("lite-route", "lite-text"))
    path = "mind>lite" if mind and lite else "mind" if mind else "lite" if lite else "none"
    end = next((s for s in reversed(names) if s in MIND_ENDS), "none") if mind else "-"
    last = f'{turn["marks"][-1][0]} t={turn["marks"][-1][1]}' if turn["marks"] else "none"
    detail = next((d for s, _, d in reversed(turn["marks"]) if s in MIND_ENDS and d), "")
    times = " ".join(f"{s}={next((t for m, t, _ in turn['marks'] if m == s), 'none')}" for s in TIMES)
    at = {s: float(t) for s, t, _ in reversed(turn["marks"]) if re.fullmatch(r"[\d.]+", t)}  # each stage's first time
    load = f' engine-load-s={at["engine-loaded"] - at["engine-load"]:.1f}' if {"engine-load", "engine-loaded"} <= set(at) else ""
    wrote = re.search(r"\bn=(\d+)", detail)
    spent = at.get("mind-done", 0) - at.get("first-token", 0)
    pace = f" tokens-per-s={(int(wrote[1]) - 1) / spent:.1f}" if wrote and "first-token" in at and spent > 0 else ""
    engine = next((d for m, _, d in turn["marks"] if m == "engine-load" and d), "")  # how it computed, when it loaded here
    return (f'STORM-STAGES turn={n} at={turn["at"]} path={path} marks={len(names)} last="{last}" end={end} {times}'
            + (f' end-detail="{detail[:80]}"' if detail else "")
            + (f' engine="{engine[:40]}"' if engine else "")
            + load + pace + f' gap-max={turn["gap"]:.3f} marks-list="{",".join(names)[:400]}"')


def unended(turn: dict, n: int) -> str | None:
    """A turn whose mind finished and that never ended (no turn-done): every mark after her mind's end with its time, so
    the last step it reached is named (run 51017382830: the 400-character list above stopped just before it). A log
    cut off right after her mind's end reads the same: `log-goes-on-s` says how long the app kept writing after it."""
    names = [s for s, _, _ in turn["marks"]]
    if "turn-done" in names or not any(s in names for s in MIND_ENDS):
        return None
    end = max(i for i, s in enumerate(names) if s in MIND_ENDS)
    after = turn["marks"][end + 1:]
    told = [f"{s}@{t}" + (f"({d[:60]})" if d else "") for s, t, d in after]
    if len(told) > 16:
        told = told[:12] + [f"...{len(told) - 15} more..."] + told[-3:]
    return (f'STORM-STAGES unended turn={n} at={turn["at"]} mind-end={turn["marks"][end][1]} '
            f'steps="{",".join(s for s in names[end + 1:] if s in STEPS) or "none"}" '
            f'log-goes-on-s={(turn["wrote"] - turn["ended"]) % 86400} after="{", ".join(told) or "nothing"}"')


def holes(text: str) -> list[tuple[str, str, int, bool]]:
    """Silences over HOLE_S in the stage log: from, to, seconds, and whether an app launch ended it."""
    out, last = [], None
    for raw in text.splitlines():
        m = re.match(r"^\S+ ((\d\d):(\d\d):(\d\d))\S*\s.*?STAGE (\S+)", raw)
        if not m:
            continue
        at = int(m[2]) * 3600 + int(m[3]) * 60 + int(m[4])
        if last and (at - last[1]) % 86400 > HOLE_S:
            out.append((last[0], m[1], (at - last[1]) % 86400, m[5] == "launch"))
        last = (m[1], at)
    return out


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("log", type=Path)
    args = parser.parse_args(argv)
    text = args.log.read_text(errors="replace") if args.log.exists() else ""
    found = turns(text)
    if not found:
        print("STORM-NOT-MEASURED stages: no \"STAGE turn\" line in the app's log (not launched with -AmikaProbeRealTurn, "
              "or the build has no TurnStages)")
        return 0
    for n, turn in enumerate(found, 1):
        print(summary(turn, n))
        if stuck := unended(turn, n):
            print(stuck)
    for start, end, seconds, launch in holes(text):
        print(f"STORM-STAGES hole from={start} to={end} s={seconds} ended-by-launch={str(launch).lower()}")
    print(f"STORM-STAGES turns={len(found)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
