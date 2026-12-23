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
The slowest turn instead of the median gave 6.4 and 4.1 on the last one, so it is not used. Background and
stop-and-new-message have 3 to 5 turns a half, and theirs moved up to 1.6 times (4.5 and 2.9); setup is a single reply. So
texting is worse at over 1.5 times the last release's number, the other three at over twice.
"""
from __future__ import annotations

import re
from dataclasses import dataclass
from statistics import median

from storm_bar import MACHINE, SETUP_END, TURN

JOURNEYS = ("setup", "texting", "background", "stop-and-new-message")
KINDS = {"background": ("background",), "stop-and-new-message": ("stop", "while-answering")}
PROMPT, REPLY, PERSONA = 250, 220, 2219  # tokens: as crash-storm's storm_bar.py counts a message, a reply, a cold start
REPLIES = {"burst": 3, "while-answering": 2}  # replies in one turn
SLOWER = {"texting": 1.5, "setup": 2.0, "background": 2.0, "stop-and-new-message": 2.0}  # over this many times is worse
APP = re.compile(r"\bSTORM-APP ([0-9a-f]{40}) harness")
TABLE = re.compile(r"^\| *([a-z][a-z-]*) *\| *(\d+(?:\.\d+)?) *\| *(\d+) *\| *(\d+) *\| *(\d+) *\| *(time|other|none|unmeasured) *\|\s*$", re.MULTILINE)
MAC = r"(?:; this Mac alone reads \d+ and writes \d+ tokens a second, \d+ ms for a \d+-token message and a \d+-token reply)*"
TIME_ALONE = re.compile(r"(?:Say hi took \d+ ms \(over \d+ ms\)|\d+ turn\(s\) over \d+ s and over what the Mac allows "
                        r"\(slowest turn \d+: \d+ ms(?:, allowed \d+)?\))" + MAC)


@dataclass(frozen=True)
class Speed:
    times: float  # the median turn, in times its Mac's own time for the same replies
    ms: int  # the median turn itself, to read; never compared
    turns: int
    threads: int  # the same number is the same kind of Mac
    fault: str  # "time": the bar failed it on time alone; "other": on something else too; "none": it passed; "unmeasured": fault_of


def parse(record: str) -> dict[str, Speed]:
    found = re.search(r"^## Speed\s*\n(.*?)(?=^## |\Z)", record, re.MULTILINE | re.DOTALL)
    return {m[1]: Speed(float(m[2]), int(m[3]), int(m[4]), int(m[5]), m[6]) for m in TABLE.finditer(found[1] if found else "")}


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
            ms = int(m[5])
            if m[4] != "true":
                continue  # not answered: the bar's own fault for it, no time to compare
            times = ms / (REPLIES.get(m[2], 1) * whole + (cold if number in first else 0))
            for journey in ("texting", *(j for j, kinds in KINDS.items() if m[2] in kinds)):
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
            speeds[journey] = Speed(round(median(t for t, _ in turns_), 1), int(median(ms for _, ms in turns_)), len(turns_), min(threads), fault)
    return speeds


def slower(journey: str, now: Speed, last: Speed) -> bool:
    return now.times > last.times * SLOWER[journey]


def refusals(failing: set[str], passed_last: set[str], now: dict[str, Speed], last: dict[str, Speed], baseline: bool,
             device_is_fast: bool, build: int) -> tuple[list[str], set[str]]:
    """(why the failing speed journeys stop the upload, those that passed in the last release and may fail now: on time
    alone, and no slower than there)."""
    why, excused = [], set()
    for journey in (j for j in JOURNEYS if j in failing):
        mine, theirs = now.get(journey), last.get(journey)
        if mine is None:
            why.append(f"{journey} fails and '## Speed' has no number for it: nobody can say it is no slower than build {build}")
            continue
        if mine.fault == "unmeasured":
            why.append(f"{journey}: the bar could not measure it (its Mac was too slow, or the harness stopped): run it again")
        if mine.fault == "time" and not device_is_fast:
            why.append(f"{journey} fails on time, and no checkup shows her real mind within its bars on the iPhone")
        if theirs is None:
            if not baseline:
                why.append(f"{journey} fails and build {build} has no speed number to compare it with")
        elif theirs.threads != mine.threads:
            why.append(f"{journey} ran on another kind of Mac than build {build}'s ({mine.threads} threads, not {theirs.threads}): run it again")
        elif slower(journey, mine, theirs):
            why.append(f"slower than build {build}: {journey} took {mine.times} times its Mac's own time, {theirs.times} there "
                       f"(over {SLOWER[journey]} times as much)")
        elif mine.fault == "time" and journey in passed_last:
            excused.add(journey)
    return why, excused


def table(speeds: dict[str, Speed]) -> str:
    rows = "\n".join(f"| {j} | {s.times} | {s.ms} | {s.turns} | {s.threads} | {s.fault} |" for j, s in speeds.items())
    return "| journey | times its Mac's own time | median ms | turns | threads | fault |\n|---|---|---|---|---|---|\n" + rows
