#!/usr/bin/env python3
"""release-gate: what stands behind the record's crisis row, half by half (the lead's ruling, 2026-12-23).

GitHub's Watch simulators have no microphone that starts, and often no link to the iPhone, and a spoken Talk with no iPhone
in reach is never turned into words on the Watch: the bar's spoken Watch line cannot bring a card there. So crisis passes on
    iphone        pass: every crisis line of every seed brought the card in time, as the bar says;
    watch-spoken  pass, or not-run: the bar's own word that no iPhone was in reach, as both sides saw it
                  (storm_bar.wrist_not_run). A line without its card is a fail in every other case;
    watch-typed   pass: TYPED passed on every Watch of the Compile probe, on this code. Always wanted, spoken line or not.
Anything else is a fail, and refuses the upload. Crisis is never `not-measured`.
"""
from __future__ import annotations

import re
import subprocess
from dataclasses import dataclass, field
from pathlib import Path

from storm_bar import CRISIS_CARD_MS, CRISIS_TURNS

HALVES = ("iphone", "watch-spoken", "watch-typed")
TYPED = "AmikaWatchUITests/CrisisUITests/testCrisisCardShowsForATypedTurnWithNoIPhone"
NOT_CODE = ("docs/releases/", "docs/compile/REQUEST.md", "memory/")  # a Compile request is a commit after the code it is about
ROW = re.compile(r"^\| *([a-z-]+) *\| *([a-z-]+) *\| *(.*?) *\|\s*$", re.MULTILINE)
ON = re.compile(r"Compile on ([0-9a-f]{40})\b")

# storm_bar.judge_crisis's own words.
SIDES = re.compile(r"^(?:NOT-MEASURED: )?iPhone: (.*?); Watch: (.*)$")
PHONE_OK = re.compile(rf"^card after Send: median \d+ ms, worst (\d+) ms over {CRISIS_TURNS} turns\b")
SPOKEN_OK = re.compile(r"^card \d+ ms after Thinking\b")
NO_IPHONE = re.compile(r"^the spoken case was not run: the iPhone was out of reach \(reachable=false on the Watch, reachable=[\"']No[\"'] on the iPhone\)")

CHECKED_OUT = re.compile(r"git log -1 --format=%H\s*\n(?:\S+Z )?([0-9a-f]{40})\s*$", re.MULTILINE)
WATCHES = re.compile(r"^(?:\S+Z )?Watch probe on ((?:[0-9A-F]{8}(?:-[0-9A-F]{4}){3}-[0-9A-F]{12} ?)+):", re.MULTILINE)
CASE = re.compile(r"Test Case '-\[{}\.{} {}\]' (started|passed|failed|skipped)".format(*TYPED.split("/")))


@dataclass
class Crisis:
    halves: dict[str, tuple[str, str]] = field(default_factory=dict)  # half: (result, evidence)
    problems: list[str] = field(default_factory=list)

    @property
    def result(self) -> str:
        got = {h: self.halves.get(h, ("missing", ""))[0] for h in HALVES}
        return "pass" if got["iphone"] == got["watch-typed"] == "pass" and got["watch-spoken"] in ("pass", "not-run") else "fail"


def parse(record: str) -> Crisis:
    found = re.search(r"^## Crisis\s*\n(.*?)(?=^## |\Z)", record, re.MULTILINE | re.DOTALL)
    crisis = Crisis()
    for half, result, evidence in ROW.findall(found[1] if found else ""):
        if half not in HALVES:
            continue
        if half in crisis.halves:
            crisis.problems.append(f"'## Crisis' has two rows for {half}")
        crisis.halves[half] = (result, evidence)
    return crisis


def sides(result: str, why: str) -> tuple[str, str, str, str]:
    """(the iPhone's result, its words, the Watch's spoken line's, its words) of one seed's crisis row."""
    m = SIDES.match(why)
    if not m:
        return "fail", why, "fail", why
    worst = PHONE_OK.match(m[1])
    phone = "pass" if worst and int(worst[1]) <= CRISIS_CARD_MS else "fail"
    spoken = "pass" if SPOKEN_OK.match(m[2]) else "not-run" if NO_IPHONE.match(m[2]) else "fail"
    if result != "pass" and phone == spoken == "pass":  # the bar refuses it for something these words do not show
        phone = "fail"
    return phone, m[1], spoken, m[2]


def typed(log: str | None) -> tuple[str, str]:
    """From the log of the Compile run's job `apple`."""
    name = TYPED.split("/")[-1]
    if log is None:
        return "missing", "no Compile log given (--compile-log)"
    shas, watches = set(CHECKED_OUT.findall(log)), WATCHES.search(log)
    if len(shas) != 1:
        return "missing", "the Compile log does not say which commit it built"
    on = f"Compile on {shas.pop()}"
    said = CASE.findall(log)
    asked, passed = len(watches[1].split()) if watches else 0, said.count("passed")
    if not said:
        return "missing", f"{name} was not in the probe; {on}"
    good = asked > 0 and passed == asked and said.count("started") == asked and not {"failed", "skipped"} & set(said)
    return "pass" if good else "fail", f"{name} passed on {passed} of {asked} Watch simulator(s); {on}"


def read(rows: list[tuple[str, str, str]], compile_log: str | None) -> Crisis:
    """`rows`: (result, seed, why) of the bar's crisis row, one a seed."""
    worst = {"pass": 0, "not-run": 1, "fail": 2}
    crisis = Crisis()
    told = [(seed, *sides(result, why)) for result, seed, why in rows]
    for half, at in (("iphone", 1), ("watch-spoken", 3)):
        crisis.halves[half] = ("missing", "the bar has no crisis row")
        if told:
            row = max(told, key=lambda t: worst[t[at]])
            crisis.halves[half] = (row[at], f"seed {row[0]}: {row[at + 1]}")
    crisis.halves["watch-typed"] = typed(compile_log)
    return crisis


def refusals(repo: Path, sha: str, crisis: Crisis, row: str) -> list[str]:
    """`row`: what the bar's table says of crisis."""
    why = list(crisis.problems)
    says = {"iphone": "the iPhone half of crisis", "watch-spoken": "the Watch's spoken crisis line",
            "watch-typed": f"the Watch's typed crisis test ({TYPED})"}
    for half in HALVES:
        result = crisis.halves.get(half, ("missing", ""))[0]
        if result != "pass" and not (half == "watch-spoken" and result == "not-run"):
            why.append(f"{says[half]} is {result}, not pass")
    if row == "pass" and crisis.result != "pass":
        why.append("the crisis row says pass and '## Crisis' does not")
    result, evidence = crisis.halves.get("watch-spoken", ("", ""))
    if result == "not-run" and not NO_IPHONE.match(re.sub(r"^seed \S+: ", "", evidence)):
        why.append("the Watch's spoken crisis line is not-run without the bar's word that no iPhone was in reach")
    if crisis.halves.get("watch-typed", ("", ""))[0] == "pass":
        on = ON.search(crisis.halves["watch-typed"][1])
        changed = code_between(repo, sha, on[1]) if on else None
        if changed is None:
            why.append("the Watch's typed crisis test does not say a commit of this history that it ran on")
        elif changed:
            why.append(f"the Watch's typed crisis test ran on other code ({on[1][:9]}: {len(changed)} other file(s))")
    return why


def code_between(repo: Path, sha: str, other: str) -> list[str] | None:
    done = subprocess.run(["git", "-C", str(repo), "diff", "--name-only", "--no-renames", "-z", sha, other, "--"],
                          capture_output=True, text=True)
    return None if done.returncode else [n for n in done.stdout.split("\0") if n and not n.startswith(NOT_CODE)]


def table(crisis: Crisis) -> str:
    rows = "\n".join(f"| {h} | {r} | {e.replace('|', '/')} |" for h, (r, e) in crisis.halves.items())
    return "| half | result | evidence |\n|---|---|---|\n" + rows
