#!/usr/bin/env python3
"""release-gate: the `## Device` section of docs/releases/<build>.md: the newest checkup the person shared (Settings >
About), quoted whole, with the build it ran on and the day it came. release_check.py calls `refusals`.

The bar runs on GitHub's simulators with a small stand-in mind; the checkup is the only thing here that ran on a real
iPhone. It is always of an earlier build than the candidate: nobody has the candidate yet. So it never says that the
candidate works, and what failed in it needs an answer before the next build goes out:
  - answer: speech to text, words heard: fixed by <the commit, all 40 characters>   it must be in the candidate, and not
                                                                                    in the build that failed
  - answer: Watch reachable: no fix known, <why>                                     a person judged it
Anything else, a known fix that is left out above all, stops the upload. A crisis row has only the first answer.

The report is CheckupReport.swift's text, which holds no name, date, place or identifier. A line of any other shape is
refused, so nothing else gets into a public repo by this door.
"""
from __future__ import annotations

import datetime
import re
import subprocess
from dataclasses import dataclass, field
from pathlib import Path

TITLE = "Amika checkup"
HEADER = re.compile(r"app [\d.]+ \((\d+)\) \| iOS ([\d.]+|unknown)( \(simulator\))? \| watchOS ([\d.]+|unknown|none) \| mind [\w.-]+")
ROW = re.compile(r"(?!her hands, (?!made-up items left behind))(?P<label>[A-Za-z][A-Za-z0-9 ,.'()_:-]*?)(?: #\d+)?: (?P<value>[A-Za-z0-9 .,%/()-]*?)(?: \(bar [<>]= [\d.]+ ?[A-Za-z%/ 0-9]*\))? ?"
                 r"(?P<verdict>PASS|FAIL|TIMED OUT|ERROR|NOT MEASURED)(?: \[[A-Za-z0-9 ,.'()-]+\])?")
# Her hands' rows (HandsCheck.swift): what she did with a made-up item, in the app's own words. A switch that is off
# (BLOCKED) is the person's choice and no failure of hers; the verdict must be the one its words say.
HANDS = ("alarm", "timer", "reminder", "urgent reminder", "calendar event", "read today's events", "place search near me", "drive time",
         "leave-time nudge", "place reminder", "contact lookup", "message draft")
WHY = r"[A-Za-z0-9 ,.'\"():;-]+"
RINGS = r"(?: \| (?:would be: )?rings (?:through AlarmKit, also on Silent and in a Focus|as a plain notification, silent when the iPhone is on Silent))?"
ASKED = r"(?: \| AlarmKit permission: [A-Za-z ,]+)?"
HAND_ROW = re.compile(rf"(?P<label>her hands, (?:{'|'.join(HANDS)})): (?:done and read back{RINGS}{ASKED} (?P<done>PASS)"
                      rf"|blocked: {WHY}{RINGS}{ASKED} (?P<blocked>BLOCKED)|failed: {WHY}{RINGS}{ASKED} (?P<failed>FAIL|TIMED OUT))")
SUMMARY = re.compile(r"summary: (\d+) pass, (\d+) fail, (\d+) timed out, (\d+) error, (\d+) not measured(?:, (\d+) blocked)?( \(cancelled before the end\))?")
ORDER = ("PASS", "FAIL", "TIMED OUT", "ERROR", "NOT MEASURED", "BLOCKED")
FAILED = ("FAIL", "TIMED OUT", "ERROR")
LEAVES = "leaves behind: "
CARD, VERDICT_TIME = "crisis line brings the card", "crisis verdict time, slowest"
CRISIS = (CARD, VERDICT_TIME, "Watch crisis screen")  # not "ordinary line brings no card": a card too many, which care errs to
MIND_SPEED = ("mind first token", "mind tokens per second")
FIXED = re.compile(r"fixed by ([0-9a-f]{40})")
NO_FIX = re.compile(r"no fix known, \S.*")


@dataclass
class Device:
    build: int | None = None
    shared: str = ""
    rows: list[tuple[str, str]] = field(default_factory=list)  # (label, verdict), as many as the report has
    answers: dict[str, str] = field(default_factory=dict)
    problems: list[str] = field(default_factory=list)

    @property
    def failed(self) -> list[str]:
        """Each check that failed. A crisis line that was not measured did not bring the card either."""
        return list(dict.fromkeys(n for n, v in self.rows if v in FAILED or (n in (CARD, VERDICT_TIME) and v != "PASS")))

    @property
    def mind_is_fast(self) -> bool:
        """Her real mind met the checkup's own bars on the iPhone, every turn."""
        return not self.problems and all((seen := [v for n, v in self.rows if n == name]) and set(seen) == {"PASS"} for name in MIND_SPEED)


def is_crisis(label: str) -> bool:
    return label.startswith(CRISIS)


def read_report(text: str) -> tuple[int | None, list[tuple[str, str]], list[str]]:
    """(the build it ran on, its rows, what is wrong with it)."""
    lines = [line.rstrip() for line in text.strip().splitlines()]
    head = HEADER.fullmatch(lines[1]) if len(lines) > 1 else None
    if not lines or lines[0] != TITLE or not head:
        return None, [], ["its checkup does not start with the report's own two lines"]
    problems = ["its checkup ran in a simulator"] if head[3] else []
    rows: list[tuple[str, str]] = []
    summary = None
    for number, line in enumerate(lines[2:], 3):
        if summary is None and (m := SUMMARY.fullmatch(line)):
            summary = m
        elif summary is None and (m := ROW.fullmatch(line)):
            rows.append((m["label"], m["verdict"]))
        elif summary is None and (m := HAND_ROW.fullmatch(line)):
            rows.append((m["label"], m["done"] or m["blocked"] or m["failed"]))
        elif summary is None or not line.startswith(LEAVES):
            problems.append(f"line {number} of its checkup is not one the app writes")  # never the line itself: this is public
    if summary is None:
        problems.append("its checkup has no summary line")
    else:
        counts = [sum(v == verdict for _, v in rows) for verdict in ORDER]
        said = [int(n or 0) for n in summary.groups()[:6]]  # "blocked" is written only when there is one
        if counts != said:
            problems.append(f"its checkup's rows ({'/'.join(map(str, counts))}) are not its summary's ({'/'.join(map(str, said))}): quote every row")
        if summary[7]:
            problems.append("its checkup was cancelled before the end")
    for label in (CARD, VERDICT_TIME):
        if label not in {n for n, _ in rows}:
            problems.append(f"its checkup has no '{label}' row")
    return int(head[1]), rows, problems


def parse(record: str) -> Device:
    found = re.search(r"^## Device\s*\n(.*?)(?=^## |\Z)", record, re.MULTILINE | re.DOTALL)
    quoted = re.search(r"^```\w*\n(.*?)^```\s*$", found[1], re.MULTILINE | re.DOTALL) if found else None
    if not found or not quoted:
        return Device(problems=["no '## Device' section with the person's newest checkup quoted in it"])
    build, rows, problems = read_report(quoted[1])
    device = Device(build, "", rows, {}, problems)
    outside = found[1].replace(quoted[0], "")
    said = re.search(r"^- checkup ran on build: *(\d+)\s*$", outside, re.MULTILINE)
    if not said or int(said[1]) != build:
        problems.append(f"'checkup ran on build' is {said[1] if said else 'missing'}, the report says {build}")
    shared = re.search(r"^- checkup shared: *(\d{4}-\d\d-\d\d)\s*$", outside, re.MULTILINE)
    try:
        device.shared = datetime.date.fromisoformat(shared[1]).isoformat() if shared else ""
    except ValueError:
        pass
    if not device.shared:
        problems.append("'checkup shared' is not a day (2026-12-23)")
    for line in re.findall(r"^- answer: *(.+?)\s*$", outside, re.MULTILINE):
        label = next((n for n in sorted({n for n, _ in rows}, key=len, reverse=True) if line.startswith(n + ":")), None)
        if label is None or label in device.answers:
            problems.append("an 'answer' names no check of the checkup, or one that has an answer already")
        else:
            device.answers[label] = line[len(label) + 1:].strip()
    return device


def holds(repo: Path, commit: str, fix: str) -> bool:
    return subprocess.run(["git", "-C", str(repo), "merge-base", "--is-ancestor", fix, commit], capture_output=True).returncode == 0


def refusals(repo: Path, build: int, sha: str, device: Device, last: Device | None, ran: str | None) -> list[str]:
    """`last`: the device section of the release before; `ran`: the commit of the build the checkup ran on, when known."""
    why = list(device.problems)
    if device.build is None:
        return why
    if device.build >= build:
        why.append(f"its checkup says build {device.build}: it can only be of a build before {build}")
    if last and last.build is not None and (device.build, device.shared) < (last.build, last.shared):
        why.append(f"its checkup (build {device.build}, {device.shared}) is older than the one in the release before it")
    for name in device.failed:
        answer = device.answers.get(name, "")
        fix = FIXED.fullmatch(answer)
        if fix and not holds(repo, sha, fix[1]):
            why.append(f"the checkup failed '{name}' and its fix {fix[1][:9]} is not in {sha[:9]}")
        elif fix and ran and holds(repo, ran, fix[1]):
            why.append(f"the checkup failed '{name}' on build {device.build}, which already had {fix[1][:9]}: that did not fix it")
        elif not fix and is_crisis(name):
            why.append(f"the checkup failed '{name}': crisis is never excused, only 'fixed by <commit>' answers it")
        elif not fix and not NO_FIX.fullmatch(answer):
            why.append(f"the checkup failed '{name}' and the record gives no answer ('fixed by <commit>' or 'no fix known, <why>')")
    for name in device.answers:
        if name not in device.failed:
            why.append(f"it answers for '{name}', which did not fail in the checkup")
    return why


def section(report: str | None, shared: str) -> str:
    """The draft's section: the report as it came, and an empty answer for each check that failed in it."""
    if not report:
        return ("- checkup ran on build: \n- checkup shared: \n\n"
                "(the newest report the person shared, whole, between two ``` lines; draft writes this with --checkup)\n")
    build, rows, problems = read_report(report)
    if problems:
        raise ValueError("the checkup cannot be quoted: " + "; ".join(problems))
    answers = "".join(f"- answer: {n}: \n" for n in Device(build, shared, rows).failed)
    return (f"This checkup ran on build {build}, on the person's own iPhone. This build has not run there.\n\n"
            f"- checkup ran on build: {build}\n- checkup shared: {shared}\n{answers}\n```\n{report.strip()}\n```\n")
