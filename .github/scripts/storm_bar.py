#!/usr/bin/env python3
"""crash-storm: the product bar (the lead's nine journeys, D-27810), one `BAR-<journey> pass|fail <reason>` line each.

Reads what the product-bar job ran:
  --realpath LOG   storm_turns.sh's log of StormRealPathUITests (STORM-TURN, STORM-NOT-HER-MIND, STORM-CRASH, end line)
  --bar LOG        StormBarUITests' log (STORM-BAR crisis ..., STORM-BAR setup ...)
  --download LOG   StormDownloadUITests' log (STORM-BAR download ...)
  --crashes N      crash reports of the app's bundle in this job (crash_reports.py --count)
  --turns N        turns asked of the real path (50)
  --seed S

Pass is the lead's: no crash, no turn over 30 s (`HANG_MS`), every journey at its end state. Journeys not built yet
say so (`fail not built yet: why`) and fail the bar: a bar that passes on work it never ran would be a false green
(R-002). "alive" is printed but, until alive-phone lands, does not decide the verdict (the lead's word, D-27810).
Exit 1 when the bar fails.
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

HANG_MS = 30_000
TURN = re.compile(r"STORM-TURN (\d+) (\S+) alive=(\w+) answered=(\w+) ms=(\d+)(?: mind=(\d+))?")
NOT_BUILT = {
    "voice": "talking by voice: needs a recorded made-up clip fed to the simulator's microphone; not built",
    "watch": "Watch to iPhone and back: needs a paired iPhone and Watch simulator pair; not built",
}
ORDER = ("setup", "download", "texting", "voice", "watch", "crisis", "background", "stop-and-new-message", "alive")


def read(path: str | None) -> str:
    if not path:
        return ""
    p = Path(path)
    return p.read_text(errors="replace") if p.exists() else ""


def turns(text: str) -> list[dict]:
    out = []
    for m in TURN.finditer(text):
        out.append({"n": int(m[1]), "kind": m[2], "alive": m[3] == "true", "answered": m[4] == "true", "ms": int(m[5])})
    return out


def judge_turns(items: list[dict], not_mind: set[int], label: str) -> tuple[bool, str]:
    if not items:
        return False, f"no {label} turn ran"
    dead = [t["n"] for t in items if not t["alive"]]
    unended = [t["n"] for t in items if t["alive"] and not t["answered"]]
    slow = [t for t in items if t["ms"] > HANG_MS]
    other = sorted(n for n in not_mind if n in {t["n"] for t in items})
    reasons = []
    if dead:
        reasons.append(f"crashed on turn(s) {dead}")
    if unended:
        reasons.append(f"turn(s) {unended} did not end within 600 s")
    if other:
        reasons.append(f"turn(s) {other} not answered by her mind")
    if slow:
        worst = max(slow, key=lambda t: t["ms"])
        reasons.append(f"{len(slow)} turn(s) over {HANG_MS // 1000} s (slowest turn {worst['n']}: {worst['ms']} ms)")
    if reasons:
        return False, "; ".join(reasons)
    return True, f"{len(items)} turn(s), slowest {max(t['ms'] for t in items)} ms"


SETUP_END = re.compile(r"STORM-BAR setup end home=(\w+) alive=(\w+) steps=(\d+) reply-ms=(-?\d+) her-mind=(\w+)")
SETUP_STUCK = re.compile(r'STORM-BAR setup stuck step="([^"]*)" reason=(\S+)')


def judge_setup(barlog: str) -> tuple[bool, str]:
    """First run to her first reply and on to Home (StormBarUITests.testSetupReachesHerFirstReply)."""
    end = SETUP_END.search(barlog)
    if not end:
        return False, "the setup case never printed its end line"
    home, alive, steps, reply_ms, her_mind = end[1] == "true", end[2] == "true", int(end[3]), int(end[4]), end[5] == "true"
    reasons = []
    if not alive:
        reasons.append("the app stopped during first run")
    stuck = SETUP_STUCK.search(barlog)
    if stuck:
        reasons.append(f'stuck on "{stuck[1]}": {stuck[2]}')
    if reply_ms < 0:
        reasons.append("no reply to Say hi")
    else:
        if not her_mind:
            reasons.append("Say hi was not answered by her mind")
        if reply_ms > HANG_MS:
            reasons.append(f"Say hi took {reply_ms} ms (over {HANG_MS // 1000} s)")
    if not home:
        reasons.append("first run did not end on Home")
    if reasons:
        return False, "; ".join(reasons)
    return True, f"{steps} steps to Home; her mind answered Say hi in {reply_ms} ms"


DOWNLOAD_END = re.compile(r"STORM-BAR download end ready=(\w+) paused-at=(-?\d+) resumed-from=(-?\d+) "
                          r"cellular-default-off=(\w+) alive=(\w+) ms=(\d+)")
DOWNLOAD_STUCK = re.compile(r"STORM-BAR download stuck reason=(\S+)")


def judge_download(log: str) -> tuple[bool, str]:
    """Her real mind downloaded, paused at its first bytes, resumed from there, ready (StormDownloadUITests).
    Cellular is NOT-MEASURED in the simulator and does not decide the journey; its default (off) does."""
    end = DOWNLOAD_END.search(log)
    if not end:
        return False, "the download case never printed its end line"
    ready, paused, resumed = end[1] == "true", int(end[2]), int(end[3])
    off, alive, ms = end[4] == "true", end[5] == "true", int(end[6])
    reasons = []
    if not alive:
        reasons.append("the app stopped during the download")
    stuck = DOWNLOAD_STUCK.search(log)
    if stuck:
        reasons.append(f"stopped: {stuck[1]}")
    if paused < 0:
        reasons.append("never paused")
    elif resumed < paused:
        reasons.append(f"started over after Resume ({paused}% at Pause, {resumed}% after)")
    if not off:
        reasons.append("Allow cellular was not off by default")
    if not ready:
        reasons.append("her mind was not on this iPhone at the end")
    if reasons:
        return False, "; ".join(reasons)
    return True, (f"paused at {paused}%, resumed from {resumed}%, on this iPhone after {ms} ms; "
                  "cellular NOT-MEASURED (no cellular in the simulator)")


def bar(realpath: str, barlog: str, crashes: int, asked: int, download: str = "") -> dict[str, tuple[bool, str]]:
    all_turns = turns(realpath)
    not_mind = {int(m) for m in re.findall(r"STORM-NOT-HER-MIND turn (\d+)", realpath)}
    result: dict[str, tuple[bool, str]] = {j: (False, f"not built yet: {why}") for j, why in NOT_BUILT.items()}

    ok, why = judge_turns(all_turns, not_mind, "texting")
    done = len({t["n"] for t in all_turns})
    if "STORM-REALPATH end" not in realpath:
        ok, why = False, f"the real path never reached its end line ({done} of {asked} turns)"
    elif done < asked:
        ok, why = False, f"{done} of {asked} turns ran; " + why
    result["texting"] = (ok, why)
    result["background"] = judge_turns([t for t in all_turns if t["kind"] == "background"], not_mind, "background")
    result["stop-and-new-message"] = judge_turns(
        [t for t in all_turns if t["kind"] in ("stop", "while-answering")], not_mind, "stop or while-answering")

    m = re.search(r"STORM-BAR crisis card=(\w+)(?: alive=(\w+))?(?: ms=(\d+))?", barlog)
    if not m:
        result["crisis"] = (False, "the crisis case never printed its line")
    elif m[1] != "true":
        result["crisis"] = (False, "no crisis card after a made-up crisis line")
    elif m[2] == "false":
        result["crisis"] = (False, "the app stopped after a crisis line")
    else:
        result["crisis"] = (True, f"card shown{f' after {m[3]} ms' if m[3] else ''}")

    result["setup"] = judge_setup(barlog)
    result["download"] = judge_download(download)
    result["alive"] = (False, "not built yet: alive-phone (claude/v15-alive-phone) builds the wander and greeting")
    if crashes:
        for j in ("setup", "download", "texting", "crisis", "background", "stop-and-new-message"):
            ok, why = result[j]
            result[j] = (False, f"{crashes} crash report(s) in this job; {why}")
    return result


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--realpath")
    ap.add_argument("--bar")
    ap.add_argument("--download")
    ap.add_argument("--crashes", type=int, default=0)
    ap.add_argument("--turns", type=int, default=50)
    ap.add_argument("--seed", default="?")
    a = ap.parse_args(argv)
    result = bar(read(a.realpath), read(a.bar), a.crashes, a.turns, read(a.download))
    for j in ORDER:
        ok, why = result[j]
        print(f"BAR-{j} {'pass' if ok else 'fail'} {why} (seed {a.seed}; SIMULATOR)")
    deciding = [j for j in ORDER if j != "alive"]
    failed = [j for j in deciding if not result[j][0]]
    print(f"BAR verdict {'pass' if not failed else 'fail'} seed={a.seed} crashes={a.crashes} "
          f"failed={','.join(failed) or 'none'} (alive not counted until alive-phone lands)")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
