#!/usr/bin/env python3
"""release-gate: how slow a journey of the bar is, as a number that can be compared between two builds.

GitHub's Macs differ in speed by over four times, one Mac from minute to minute too (run 51317085668's first-run Mac gave
16,502 ms and then 3,613 ms for the same work), so milliseconds of two runs say nothing side by side. Each turn is divided
by what the same replies take its own Mac with no app around them (storm_machine.py's best reading there, STORM-MACHINE), and
a journey's number is the median of its turns: "2.6 times its Mac's own time".

How steady that is, from the two halves of one commit's 50 texting turns, each on its own Mac:
    run 51255795556 (74bc890cc)  3.9 and 3.3
    run 51292323551 (343fcda65)  4.2 and 4.1
    run 51317085668 (381f396be)  2.6 and 2.6
Background and stop-and-new-message have 3 to 5 turns a half, and theirs moved up to 1.6 times (4.5 and 2.9); setup is a
single reply. So texting is worse at over 1.5 times the last release's number, the other three at over twice.

The median alone hides slow turns: 20 of 50 at 90 s where 5 were before can have the same one (release-qa, MUST 2). Two more
numbers are compared:
    slow tenth  one turn in ten took this many times its Mac's own time or more, by the same limits as the median. The same
                halves gave 6.2 and 5.9, 5.7 and 5.8, 5.0 and 3.6;
    late        turns over 8 times, or never answered. Those runs had 1 such answered turn in 149 (8.7), so more than 2 turns
                above the last release's share is worse.
"""
from __future__ import annotations

import math
import re
from dataclasses import dataclass
from statistics import median

from storm_bar import MACHINE, SETUP_END, TURN

JOURNEYS = ("setup", "texting", "background", "stop-and-new-message")
KINDS = {"background": ("background",), "stop-and-new-message": ("stop", "while-answering")}
PROMPT, REPLY, PERSONA = 250, 220, 2219  # tokens: as crash-storm's storm_bar.py counts a message, a reply, a cold start
REPLIES = {"burst": 3, "while-answering": 2}  # replies in one turn
SLOWER = {"texting": 1.5, "setup": 2.0, "background": 2.0, "stop-and-new-message": 2.0}  # over this many times is worse
LATE = 8  # times its Mac's own time
MORE_LATE = 2  # turns
APP = re.compile(r"\bSTORM-APP ([0-9a-f]{40}) harness")
TABLE = re.compile(r"^\| *([a-z][a-z-]*) *\| *(\d+(?:\.\d+)?) *\| *(\d+(?:\.\d+)?) *\| *(\d+) *\| *(\d+) *\| *(\d+) *\| *(\d+) *\| *(time|other|none|unmeasured) *\|\s*$", re.MULTILINE)
MAC = r"(?:; this Mac alone reads \d+ and writes \d+ tokens a second, \d+ ms for a \d+-token message and a \d+-token reply)*"
TIME_ALONE = re.compile(r"(?:Say hi took \d+ ms \(over \d+ ms\)|\d+ turn\(s\) over \d+ s and over what the Mac allows "
                        r"\(slowest turn \d+: \d+ ms(?:, allowed \d+)?\))" + MAC)


@dataclass(frozen=True)
class Speed:
    times: float  # the median turn, in times its Mac's own time for the same replies
    tenth: float  # the turn that one in ten is as slow as or slower, in the same times
    late: int  # turns over LATE times, or never answered
    ms: int  # the median turn itself, to read; never compared
    turns: int  # answered
    threads: int  # the same number is the same kind of Mac
    fault: str  # "time": the bar failed it on time alone; "other": on something else too; "none": it passed; "unmeasured": fault_of


def parse(record: str) -> dict[str, Speed]:
    found = re.search(r"^## Speed\s*\n(.*?)(?=^## |\Z)", record, re.MULTILINE | re.DOTALL)
    return {m[1]: Speed(float(m[2]), float(m[3]), int(m[4]), int(m[5]), int(m[6]), int(m[7]), m[8]) for m in TABLE.finditer(found[1] if found else "")}


def fault_of(why: list[str]) -> str:
    """Of the bar's words for each seed that failed. "unmeasured": it said of one that it could not judge it (a Mac too slow,
    a harness that stopped), so the bar is run again."""
    if any(w.startswith("NOT-MEASURED") for w in why):
        return "unmeasured"
    return "time" if why and all(TIME_ALONE.fullmatch(w) for w in why) else "other"


def read(logs: list[str], sha: str, whys: dict[str, tuple[str, list[str]]]) -> dict[str, Speed]:
    """From the logs of the Macs that ran them (jobs `product-bar first-run` and `product-bar texting-N`). `whys`: per
    journey its result and what the bar said of each seed that failed."""
    found: dict[str, list[tuple[float, int]]] = {j: [] for j in JOURNEYS}
    unanswered = dict.fromkeys(JOURNEYS, 0)
    threads: set[int] = set()
    for log in dict.fromkeys(logs):
        if set(APP.findall(log)) != {sha}:
            raise ValueError(f"a speed log is not about {sha[:9]}")
        machine = MACHINE.findall(log)
        if not machine:
            raise ValueError("a speed log has no STORM-MACHINE line: its Mac's own speed is not known, run it again")
        threads |= {int(t) for t, _, _ in machine}
        prompt, reply = max(float(p) for _, p, _ in machine), max(float(r) for _, _, r in machine)
        whole, cold = (PROMPT / prompt + REPLY / reply) * 1000, PERSONA / prompt * 1000
        first = set(re.findall(r"STORM-REALPATH start turns=\d+ first=(\d+)", log))
        turns = {m[1]: m for m in TURN.finditer(log)}  # a line can be printed twice
        for number, m in turns.items():
            ms, of = int(m[5]), ("texting", *(j for j, kinds in KINDS.items() if m[2] in kinds))
            if m[4] != "true":  # no time to compare
                for journey in of:
                    unanswered[journey] += 1
                continue
            times = ms / (REPLIES.get(m[2], 1) * whole + (cold if number in first else 0))
            for journey in of:
                found[journey].append((times, ms))
        for m in {m[4]: m for m in SETUP_END.finditer(log)}.values():
            if int(m[4]) >= 0:
                found["setup"].append((int(m[4]) / (whole + cold), int(m[4])))
    if len(threads) > 1:
        raise ValueError("the speed logs are of two kinds of Mac")
    speeds = {}
    for journey, turns_ in found.items():
        if turns_:
            result, why = whys.get(journey, ("fail", []))
            fault = "none" if result == "pass" else fault_of(why)
            times = sorted(t for t, _ in turns_)
            speeds[journey] = Speed(round(median(times), 1), round(times[math.ceil(0.9 * len(times)) - 1], 1),
                                    sum(t > LATE for t in times) + unanswered[journey], int(median(ms for _, ms in turns_)),
                                    len(turns_), min(threads), fault)
    return speeds


def slower(journey: str, now: Speed, last: Speed) -> str:
    """How it is slower than `last`; empty when it is not."""
    limit = SLOWER[journey]
    for mine, theirs, what in ((now.times, last.times, "took"), (now.tenth, last.tenth, "had one turn in ten at")):
        if mine > theirs * limit:
            return f"{what} {mine} times its Mac's own time, {theirs} there (over {limit} times as much)"
    if now.late > last.late * now.turns / last.turns + MORE_LATE:
        return (f"had {now.late} turn(s) over {LATE} times its Mac's own time or never answered beside {now.turns} answered, "
                f"{last.late} beside {last.turns} there")
    return ""


def refusals(failing: set[str], now: dict[str, Speed], shipped: list[tuple[int, dict[str, Speed]]], baseline: bool,
             device_is_fast: bool) -> list[str]:
    """Why the failing speed journeys stop the upload. `shipped`: the releases before, newest first, all of them: each may
    be a little slower than the one before it (1.4 times, every time), so a journey is compared with every one."""
    why = []
    build = shipped[0][0]
    for journey in (j for j in JOURNEYS if j in failing):
        mine = now.get(journey)
        if mine is None:
            why.append(f"{journey} fails and '## Speed' has no number for it: nobody can say it is no slower than build {build}")
            continue
        if mine.fault == "unmeasured":
            why.append(f"{journey}: the bar could not measure it (its Mac was too slow, or the harness stopped): run it again")
        if mine.fault == "time" and not device_is_fast:
            why.append(f"{journey} fails on time, and no checkup shows her real mind within its bars on the iPhone")
        last = shipped[0][1].get(journey)
        if last is None and not baseline:
            why.append(f"{journey} fails and build {build} has no speed number to compare it with")
        elif last and last.threads != mine.threads:
            why.append(f"{journey} ran on another kind of Mac than build {build}'s ({mine.threads} threads, not {last.threads}): run it again")
        for older, speeds in shipped:
            theirs = speeds.get(journey)
            if theirs and theirs.threads == mine.threads and (how := slower(journey, mine, theirs)):
                why.append(f"slower than build {older}: {journey} {how}")
                break
    return why


def table(speeds: dict[str, Speed]) -> str:
    rows = "\n".join(f"| {j} | {s.times} | {s.tenth} | {s.late} | {s.ms} | {s.turns} | {s.threads} | {s.fault} |" for j, s in speeds.items())
    return f"| journey | times its Mac's own time | slow tenth | late (over {LATE} times, or no answer) | median ms | turns | threads | fault |\n|---|---|---|---|---|---|---|---|\n" + rows
