#!/usr/bin/env python3
"""release-gate: the `## Device` section of docs/releases/<build>.md: the newest checkup the person shared (Settings >
About), quoted whole, with the build it ran on and the day it came. release_check.py calls `refusals`.

The bar runs on GitHub's simulators with a small stand-in mind; the checkup is the only thing here that ran on a real
iPhone. It is always of an earlier build than the candidate: nobody has the candidate yet. So it never says that the
candidate works, and what failed in it needs an answer before the next build goes out:
  - answer: speech to text, words heard: fixed by <the commit, all 40 characters>, test HeardPhrasesTests/severalPhrases
        the commit must be in the candidate and not in the build that failed; the test must be in the candidate, and new or
        changed since that build: one that was there already did not catch it
  - answer: Watch reachable: no fix known, <why>; release-qa: accepted, <its reason>
        the reviewer's ruling, not the word of whoever wrote the record
Anything else, a known fix that is left out above all, stops the upload. A crisis row has only the first answer.

The report is CheckupReport.swift's text, which holds no name, date, place or identifier. A line of any other shape is
refused, so nothing else gets into a public repo by this door.

`- fixed: <what it was>: fixed by <commit>, test <Suite/test>` lines name other faults that this build closes; the same check
reads them.
"""
from __future__ import annotations

import datetime
import re
import subprocess
from dataclasses import dataclass, field
from pathlib import Path

TITLE = "Amika checkup"
HEADER = re.compile(r"app [\d.]+ \((\d+)\) \| iOS ([\d.]+|unknown)( \(simulator\))? \| watchOS ([\d.]+|unknown|none) \| mind [\w.-]+")
ROW = re.compile(r"(?P<label>[A-Za-z][A-Za-z0-9 ,.'()_:-]*?)(?: #\d+)?: (?P<value>[A-Za-z0-9 .,%/()-]*?)(?: \(bar [<>]= [\d.]+ ?[A-Za-z%/ 0-9]*\))? ?"
                 r"(?P<verdict>PASS|FAIL|TIMED OUT|ERROR|NOT MEASURED)(?: \[[A-Za-z0-9 ,.'()-]+\])?")
SUMMARY = re.compile(r"summary: (\d+) pass, (\d+) fail, (\d+) timed out, (\d+) error, (\d+) not measured( \(cancelled before the end\))?")
ORDER = ("PASS", "FAIL", "TIMED OUT", "ERROR", "NOT MEASURED")
FAILED = ("FAIL", "TIMED OUT", "ERROR")
LEAVES = "leaves behind: "
CARD, VERDICT_TIME = "crisis line brings the card", "crisis verdict time, slowest"
CRISIS = (CARD, VERDICT_TIME, "Watch crisis screen")  # not "ordinary line brings no card": a card too many, which care errs to
MIND_SPEED = ("mind first token", "mind tokens per second")
FIXED = re.compile(r"fixed by ([0-9a-f]{40}), test ([A-Za-z_]\w*)/([A-Za-z_]\w*)")
NO_FIX = re.compile(r"no fix known, \S.*; release-qa: accepted, \S.*")
HOW = "'fixed by <commit>, test <Suite/test>'"
# The simulators' checkup excuses these (storm_screens.CHECKUP_EXCUSED), so only the person's iPhone judges them.
ONLY_THE_IPHONE = ("launch cold", *MIND_SPEED, "main-thread hangs over 250 ms")


@dataclass
class Device:
    build: int | None = None
    shared: str = ""
    rows: list[tuple[str, str]] = field(default_factory=list)  # (label, verdict), as many as the report has
    answers: dict[str, str] = field(default_factory=dict)
    fixed: list[tuple[str, str]] = field(default_factory=list)  # (what it was, "fixed by ...")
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
        elif summary is None or not line.startswith(LEAVES):
            problems.append(f"line {number} of its checkup is not one the app writes")  # never the line itself: this is public
    if summary is None:
        problems.append("its checkup has no summary line")
    else:
        counts = [sum(v == verdict for _, v in rows) for verdict in ORDER]
        if counts != [int(n) for n in summary.groups()[:5]]:
            problems.append(f"its checkup's rows ({'/'.join(map(str, counts))}) are not its summary's ({'/'.join(summary.groups()[:5])}): quote every row")
        if summary[6]:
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
    device = Device(build, "", rows, {}, [], problems)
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
    for line in re.findall(r"^- fixed: *(.+?)\s*$", outside, re.MULTILINE):
        what, _, by = line.rpartition(": ")
        device.fixed.append((what or line, by))
    return device


def holds(repo: Path, commit: str, fix: str) -> bool:
    return subprocess.run(["git", "-C", str(repo), "merge-base", "--is-ancestor", fix, commit], capture_output=True).returncode == 0


def test_file(repo: Path, commit: str, suite: str, name: str) -> tuple[str, str] | None:
    """(path, text) of the file at `commit` that has this test: a Swift type or a Python file of that name, with that function."""
    found = subprocess.run(["git", "-C", str(repo), "grep", "-l", "-E", rf"(func|def) {name}\(", commit, "--", "*.swift", "*.py"],
                           capture_output=True, text=True).stdout.splitlines()
    for path in (f.split(":", 1)[1] for f in found):
        text = subprocess.run(["git", "-C", str(repo), "show", f"{commit}:{path}"], capture_output=True, text=True).stdout
        at_home = Path(path).stem == suite if path.endswith(".py") else re.search(rf"\b(?:struct|class|extension|enum|actor) {suite}\b", text)
        if at_home and ("Tests/" in path or Path(path).name.startswith("test_")):
            return path, text
    return None


def not_fixed(repo: Path, sha: str, fix: re.Match, ran: str | None, build: int | None) -> str:
    """Why this fix does not answer a fault seen on `build` (its commit `ran`, when known); empty when it does."""
    commit, test = fix[1], f"{fix[2]}/{fix[3]}"
    if not holds(repo, sha, commit):
        return f"its fix {commit[:9]} is not in {sha[:9]}"
    if ran and holds(repo, ran, commit):
        return f"build {build} already had {commit[:9]}: that did not fix it"
    now = test_file(repo, sha, fix[2], fix[3])
    if now is None:
        return f"its test {test} is not in {sha[:9]}"
    if ran and test_file(repo, ran, fix[2], fix[3]) == now:
        return f"its test {test} was in build {build} as it is now, and did not catch it"
    return ""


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
        if fix:
            if wrong := not_fixed(repo, sha, fix, ran, device.build):
                why.append(f"the checkup failed '{name}' and {wrong}")
        elif is_crisis(name):
            why.append(f"the checkup failed '{name}': crisis is never excused, only {HOW} answers it")
        elif not NO_FIX.fullmatch(answer):
            why.append(f"the checkup failed '{name}' and the record gives no answer ({HOW}, or 'no fix known, <why>; release-qa: accepted, <reason>')")
    for what, by in device.fixed:
        fix = FIXED.fullmatch(by)
        wrong = not_fixed(repo, sha, fix, ran, device.build) if fix else f"it does not say {HOW}"
        if wrong:
            why.append(f"it says '{what}' is fixed, and {wrong}")
    for name in device.answers:
        if name not in device.failed:
            why.append(f"it answers for '{name}', which did not fail in the checkup")
    return why


def only_there(device: Device) -> list[str]:
    """What the checkup said of each thing that no simulator judges, for the check to print."""
    said = {n: "/".join(dict.fromkeys(v for m, v in device.rows if m == n)) or "not in it" for n in ONLY_THE_IPHONE}
    return [f"RELEASE-CHECK only the person's iPhone judges this, and it ran build {device.build}: '{n}' {v}" for n, v in said.items()]


def section(report: str | None, shared: str) -> str:
    """The draft's section: the report as it came, and an empty answer for each check that failed in it."""
    if not report:
        return ("- checkup ran on build: \n- checkup shared: \n\n"
                "(the newest report the person shared, whole, between two ``` lines; draft writes this with --checkup)\n")
    build, rows, problems = read_report(report)
    if problems:
        raise ValueError("the checkup cannot be quoted: " + "; ".join(problems))
    answers = "".join(f"- answer: {n}: \n" for n in Device(build, shared, rows).failed)
    return (f"This checkup ran on build {build}, on the person's own iPhone. This build has not run there.\n"
            "Launch time, her mind's speed and hangs over 250 ms are judged only there: the simulators' checkup excuses them.\n\n"
            f"- checkup ran on build: {build}\n- checkup shared: {shared}\n{answers}\n```\n{report.strip()}\n```\n\n"
            "### Seen on the iPhone beside the checkup\n\n(what was tried there, on which build, and what came: turn times, Talk, reminders, care)\n\n"
            f"### Other faults this build closes\n\n(one line each: `- fixed: what it was: fixed by <40 characters>, test Suite/test`)\n")
