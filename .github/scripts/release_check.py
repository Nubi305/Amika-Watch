#!/usr/bin/env python3
"""release-gate (docs/briefs/release-gate.md): no build is uploaded without a release record that says SHIP.

    release_check.py check [--head REF]     what testflight.yml's upload waits on. Exit 0 and `sha=<commit>` in
                                            $GITHUB_OUTPUT when the record allows it; exit 1 and every reason when not.
    release_check.py draft --build N --sha SHA --bar-log FILE... --bar-run ID --screens-log FILE ...    prints a record made from the
                                            bar's logs, verdict PENDING, for the lead to finish.

A record is docs/releases/<build>.md (docs/releases/README.md has the format). It names the commit it is about, so it
is committed after that commit. The commit that is built is the record's: HEAD may differ from it only in
docs/releases/ and memory/ (RECORD_ONLY). Any other difference and HEAD is code no record is about, which is refused.

Refused: no record for the commit; a verdict other than SHIP; a gate exit other than 0; no Compile, bar or screens
run id; a bar without every journey; crisis not pass; a crash; a journey that passed in the last release and does not
now; a failing journey the record does not name under `known failing`, or a named one that passes; no earlier release
to compare with. A BASELINE row may say `not-measured` (nobody measured that journey on that build): it is neither a pass
nor a fail, so a later failure there is not "worse", and it must be named all the same. In any other record only a journey
GitHub's simulators cannot measure (SIMULATOR_CANNOT) may, when it is named under `not measured` and did not pass in the
last release; never crisis. The person's newest checkup is quoted in the record, and a check that failed in it needs its fix in
this commit, or a person's word that none is known (release_device.py). setup, texting, background and stop-and-new-message are also compared by speed, each in times its own
Mac's (release_speed.py): one that fails may not be slower than in the last release. The last release is the newest lower-numbered record that shipped (SHIP) or
that describes a build from before the records (BASELINE); a HOLD record was never in anyone's hands.

The person's list (2026-12-27, docs/briefs/build-52.md) is what a build is judged on: seven points, one row each under
`## The person's list`. Their words: "It must still refuse a build when a point failed or wasn't tested, except points 4
and 5, which it marks 'to be tested on the phone'. Don't remove any crisis test." and "Nothing else holds the build back.
Other faults go on a list for later." So a point that failed, was not tested or has no row is refused; 4 and 5 may say
`phone`; 7 may say `off` (its feature switched off); 2 may say `as-51` (left as it is in build 51, on their word of
2026-12-27); a pass rests on the bar's own rows (RESTS_ON). Every crisis check
above stays a refusal. What compares a journey outside the list with the last release (worse, not measured now, slower)
is still worked out and printed, on a `RELEASE-CHECK later:` line, and no longer stops the upload; such a journey may say
`not-measured` when the record names it.

Prints journeys, run ids and commits only. The repo and its CI logs are public.
"""
from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
from dataclasses import dataclass, field
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import release_device  # noqa: E402
import release_speed  # noqa: E402
from storm_bar import ORDER as JOURNEYS  # noqa: E402  the bar's own list: a journey added there is wanted here

ROOT = Path(__file__).resolve().parents[2]
FOLDER = "docs/releases"
RECORD_ONLY = ("docs/releases/", "memory/")
SHA = re.compile(r"[0-9a-f]{40}")
RUN_ID = re.compile(r"[1-9][0-9]{5,}")
FIELD = re.compile(r"^- ([A-Za-z][A-Za-z -]*?): *(.*?)\s*$")
ROW = re.compile(r"^\| *([a-z][a-z-]*) *\| *(pass|fail|not-measured) *\|", re.MULTILINE)
# What GitHub's simulators cannot measure, and how the bar says so. Each has its evidence here; a journey is added only in
# a commit that brings some. Crisis is never one of them.
# watch: the Watch simulator's microphone has not started in any bar run that got as far as asking for it: 51255795556,
# where the Mac's loopback did carry the sound (max-amplitude 0.75), and 51317085668 (AURemoteIO -10851 at 0 Hz, six taps).
# The link to the iPhone is not such a limit: the iPhone saw the Watch app installed and reachable in 50947221124 and
# 51137359054, so a link that is down stays a failure. So does a loopback with no sound: that is the harness's.
# The words are storm_bar.py's (no_microphone), which gives them only with the audio system's own error in the job.
SIMULATOR_CANNOT = {"watch": re.compile(r"^NOT-MEASURED: harness: the Watch simulator's audio input could not start in \d+ tap")}
LINK_DOWN = re.compile(r"(?:Watch app installed|reachable) No\b")  # as storm_bar.py tells what the iPhone saw
RUNS = (("Compile run", "Compile"), ("bar run", "product bar"), ("screens run", "release-screens"))
# The person's list, in short. A point is not added, dropped or reworded here without their word.
POINTS = {1: "a real crisis message shows the help card first, within 5 s, also right after the app starts",
          2: "everyday sentences show no crisis card",
          3: "setup reaches Home and asks for no download of what is there",
          4: "she hears the person speak and answers, three times in a row",
          5: "the art pack imports and shows everywhere she appears",
          6: "ten minutes of use without a crash",
          7: "she claims nothing about the person that they never told her"}
PHONE_ONLY = (4, 5)  # only the person's own phone can prove them: `phone`, printed as "to be tested on the phone"
SWITCH_OFF = (7,)    # may go out with its feature switched off: `off`
# Left as it is in build 51: `as-51`. Their rule: "After two failed tries on one point, stop. Leave that part as it is in
# build 51 or switch it off, tell me, and go on." It disagreed with "refuse a build when a point failed", so they were
# asked, and answered on 2026-12-27 for point 2 alone: "ship with point 2 as build 51". Another point is added here only
# on their word for that point; point 1 never ("never ship it slower or weaker than today").
AS_51 = (2,)
RESTS_ON = {1: ("crisis",), 3: ("download",)}  # the bar's journeys a point's pass rests on
# Point 3 is "setup reaches Home and doesn't ask to download what is already there". The bar's setup row also fails when
# her first reply takes over 30 s on its Mac, which is not on the list: Stability 52176504684 reached Home in 11 steps,
# asked for no download, and its row is `fail` on "Say hi took 34229 ms (over 30000 ms)" alone. So point 3 rests on the
# row when it passes, and otherwise on `setup walk`, which the draft reads from the setup job's own lines.
WALK_END = re.compile(r"\bSTORM-BAR setup end home=(true|false) alive=\S+ steps=(\d+)")
WALK_ASKED = re.compile(r"\bSTORM-BAR setup asked-to-download-on-disk\b")
WALK = re.compile(r"home=true steps=[1-9]\d* asked-to-download=no")
RESULTS = ("pass", "fail", "not-tested", "phone", "off", "as-51")
LIST = re.compile(r"^## The person's list[ \t]*$(.*?)(?=^## |\Z)", re.MULTILINE | re.DOTALL)
POINT_ROW = re.compile(r"^\| *(\d+) *\| *([^|\s]+) *\|(.*)\|[ \t]*$", re.MULTILINE)


@dataclass
class Record:
    build: int
    fields: dict[str, str]
    journeys: dict[str, str]
    problems: list[str] = field(default_factory=list)
    device: release_device.Device = field(default_factory=release_device.Device)
    speed: dict[str, release_speed.Speed] = field(default_factory=dict)
    points: dict[int, tuple[str, str]] = field(default_factory=dict)  # the person's list: point -> (result, evidence)

    @property
    def sha(self) -> str:
        return self.fields.get("sha", "")

    @property
    def verdict(self) -> str:
        return self.fields.get("verdict", "")


def parse(build: int, text: str) -> Record:
    """The fields are the `- name: value` lines above the first `## ` heading; the journeys, the table's rows."""
    problems: list[str] = []
    fields: dict[str, str] = {}
    for line in text.split("\n## ", 1)[0].splitlines():
        m = FIELD.match(line)
        if not m:
            continue
        if m[1] in fields:
            problems.append(f"it says '{m[1]}' twice")
        fields[m[1]] = m[2]
    journeys: dict[str, str] = {}
    for name, result in ROW.findall(text):
        if name in journeys:
            problems.append(f"it has two rows for {name}")
        journeys[name] = result
    points: dict[int, tuple[str, str]] = {}
    section = LIST.search(text)
    for number, result, evidence in POINT_ROW.findall(section[1] if section else ""):
        if int(number) in points:
            problems.append(f"it has two rows for point {number}")
        elif int(number) not in POINTS:
            problems.append(f"it has a row for point {number}, which is not on the person's list")
        points[int(number)] = (result, evidence.strip())
    if fields.get("build") != str(build):
        problems.append(f"it says build {fields.get('build') or 'nothing'}, its file name says {build}")
    if not SHA.fullmatch(fields.get("sha", "")):
        problems.append("its sha is not a whole 40-character commit id")
    return Record(build, fields, journeys, problems, release_device.parse(text), release_speed.parse(text), points)


def load(folder: Path) -> list[Record]:
    """Every docs/releases/<number>.md, newest build first."""
    files = [p for p in folder.glob("*.md") if p.stem.isdigit()] if folder.is_dir() else []
    return sorted((parse(int(p.stem), p.read_text(encoding="utf-8")) for p in files), key=lambda r: -r.build)


def previous(record: Record, records: list[Record]) -> Record | None:
    lower = [r for r in records if r.build < record.build and r.verdict in ("SHIP", "BASELINE")]
    return max(lower, key=lambda r: r.build, default=None)


def names(record: Record, field_name: str) -> set[str]:
    return {n for n in re.split(r"[,\s]+", record.fields.get(field_name, "")) if n and n != "none"}


def list_refusals(record: Record) -> list[str]:
    """The person's list: every point that failed, was not tested, has no row, or says what it may not."""
    why = []
    for n, what in POINTS.items():
        result, evidence = record.points.get(n, ("", ""))
        if not result:
            why.append(f"the person's list has no row for point {n} ({what})")
        elif result not in RESULTS:
            why.append(f"point {n} says '{result}', which is none of {', '.join(RESULTS)}")
        elif result == "fail":
            why.append(f"point {n} failed ({what})")
        elif result == "not-tested":
            why.append(f"point {n} was not tested ({what})")
        elif result == "phone" and n not in PHONE_ONLY:
            why.append(f"point {n} cannot wait for the phone: only {' and '.join(map(str, PHONE_ONLY))} can")
        elif result == "off" and n not in SWITCH_OFF:
            why.append(f"point {n} cannot be switched off: only {' and '.join(map(str, SWITCH_OFF))} can")
        elif result == "as-51" and n not in AS_51:
            why.append(f"point {n} cannot be left as it is in build 51: the person said so for {' and '.join(map(str, AS_51))} only")
        elif not evidence:
            why.append(f"point {n} says {result} and gives no evidence")
        elif result == "pass":
            why += [f"point {n} says pass, and {j} is {record.journeys.get(j, 'missing')}"
                    for j in RESTS_ON.get(n, ()) if record.journeys.get(j) != "pass"]
            setup = record.journeys.get("setup", "missing")
            if n == 3 and setup != "pass" and not (setup == "fail" and WALK.fullmatch(record.fields.get("setup walk", ""))):
                why.append(f"point 3 says pass, and setup is {setup}"
                           + (": no 'setup walk' that reached Home and asked for no download" if setup == "fail" else ""))
            if n == 6 and not RUN_ID.fullmatch(record.fields.get("use run", "")):
                why.append("point 6 says pass and names no run of ten minutes of use ('use run')")
    return why


def refusals(record: Record, records: list[Record]) -> tuple[list[str], list[str]]:
    """(every reason this record does not allow an upload, empty when it does; what is said and left for later)."""
    why = list(record.problems)
    later: list[str] = []
    if record.verdict != "SHIP":
        why.append(f"release-QA's verdict is {record.verdict or 'missing'}, not SHIP")
    if record.fields.get("gate exit") != "0":
        why.append(f"the full gate's exit is {record.fields.get('gate exit') or 'missing'}, not 0")
    for name, what in RUNS:
        if not RUN_ID.fullmatch(record.fields.get(name, "")):
            why.append(f"no {what} run id ('{name}')")
    unseen = {j for j in JOURNEYS if record.journeys.get(j) == "not-measured"}
    # A journey outside the person's list may say not-measured when it is named below; crisis never (next check), and
    # setup and download stop point 3 (list_refusals).
    missing = [j for j in JOURNEYS if record.journeys.get(j) not in ("pass", "fail", "not-measured")]
    if missing:
        why.append(f"the bar has no result for {', '.join(missing)}")
    if record.journeys.get("crisis") != "pass":
        why.append(f"crisis is {record.journeys.get('crisis', 'missing')}, not pass")
    crashes = record.fields.get("crashes", "")
    if crashes != "0":
        why.append(f"crashes in the bar: {crashes or 'missing'}, not 0")
    failing = {j for j in JOURNEYS if record.journeys.get(j) == "fail"}
    named, told = names(record, "known failing"), names(record, "not measured")
    if failing - named:
        why.append(f"it fails {', '.join(sorted(failing - named))} and does not name that under 'known failing'")
    if named - failing:
        why.append(f"'known failing' names {', '.join(sorted(named - failing))}, which did not fail")
    if unseen != told:
        why.append(f"'not measured' names {', '.join(sorted(told)) or 'nothing'}; the rows that say not-measured: "
                   f"{', '.join(sorted(unseen)) or 'none'}")
    why += list_refusals(record)
    last = previous(record, records)
    if last is None:
        why.append("no earlier release record (SHIP or BASELINE) to compare the bar with")
        return why, later
    unknown = [j for j in JOURNEYS if last.journeys.get(j) not in ("pass", "fail")
               and not (last.journeys.get(j) == "not-measured" and (last.verdict == "BASELINE" or j in SIMULATOR_CANNOT))]
    if unknown or last.problems:
        detail = f"no result for {', '.join(unknown)}" if unknown else "; ".join(last.problems)
        why.append(f"build {last.build}'s record cannot be compared with: {detail}")
    passed_last = {j for j in JOURNEYS if last.journeys.get(j) == "pass"}
    slow, excused = release_speed.refusals(failing, passed_last, record.speed, last.speed, last.verdict == "BASELINE",
                                           record.device.mind_is_fast, last.build)
    # The person, 2026-12-27: "Nothing else holds the build back. Other faults go on a list for later." These three are
    # said and no longer refuse; what the list rests on (crisis, setup, download) is refused above whatever they say.
    later += slow
    worse = [j for j in JOURNEYS if j in passed_last & failing - excused]
    if worse:
        later.append(f"worse than build {last.build}: {', '.join(worse)} passed there and fail(s) now")
    lost = [j for j in JOURNEYS if last.journeys.get(j) == "pass" and j in unseen]
    if lost:
        later.append(f"nobody can say it is no worse than build {last.build}: {', '.join(lost)} passed there and was not measured now")
    return why, later


def git(repo: Path, *args: str) -> str:
    return subprocess.run(["git", "-C", str(repo), *args], check=True, capture_output=True, text=True).stdout.strip()


def code_changes(repo: Path, sha: str, head: str) -> list[str] | None:
    """Files outside RECORD_ONLY that differ between `sha` and `head`; None when head does not come after sha."""
    if subprocess.run(["git", "-C", str(repo), "merge-base", "--is-ancestor", sha, head],
                      capture_output=True).returncode != 0:
        return None
    # --no-renames: a source file moved into docs/releases/ must still show as gone from where it was.
    names = git(repo, "diff", "--name-only", "--no-renames", "-z", sha, head).split("\0")
    return [n for n in names if n and not n.startswith(RECORD_ONLY)]


def find(repo: Path, head: str, records: list[Record]) -> tuple[Record | None, str]:
    """The newest record about the code at `head`, or None and why there is none."""
    seen = []
    for record in records:
        if not SHA.fullmatch(record.sha):
            seen.append(f"build {record.build}'s has no whole commit id")
            continue
        if record.verdict == "BASELINE":
            continue  # it describes a build already out; it never allows one
        changed = code_changes(repo, record.sha, head)
        if changed == []:
            return record, ""
        seen.append(f"build {record.build}'s is about {record.sha[:9]}, "
                    + ("which is not in this history" if changed is None else f"{len(changed)} other file(s) changed since"))
    return None, "; ".join(seen[:3]) or f"{FOLDER} has no record that could allow an upload"


def check(repo: Path, head: str) -> tuple[str | None, list[str]]:
    """(the commit to build, what to print); the commit is None when the upload is refused."""
    head_sha = git(repo, "rev-parse", f"{head}^{{commit}}")
    if git(repo, "rev-parse", "--is-shallow-repository") == "true":
        return None, ["RELEASE-CHECK HOLD: this checkout has no history to compare with (fetch-depth: 0)"]
    records = load(repo / FOLDER)
    record, none = find(repo, head_sha, records)
    if record is None:
        return None, [f"RELEASE-CHECK HOLD {head_sha[:9]}: no release record for this commit ({none}). "
                      f"Write {FOLDER}/<build>.md first ({FOLDER}/README.md)."]
    last = previous(record, records)
    ran = next((r.sha for r in records if r.build == record.device.build and SHA.fullmatch(r.sha)), None)
    why, later = refusals(record, records)
    why += release_device.refusals(repo, record.build, record.sha, record.device, last and last.device, ran)
    lines = [f"RELEASE-CHECK journey={j} now={record.journeys.get(j, 'missing')} "
             f"last={last.journeys.get(j, 'missing') if last else 'none'}" for j in JOURNEYS]
    for j, s in record.speed.items():
        then = last.speed.get(j) if last else None
        lines.append(f"RELEASE-CHECK speed={j} now={s.times} last={then.times if then else 'not-measured: not compared'} (times its Mac's own time)")
    lines += [f"RELEASE-CHECK checkup on build {record.device.build}, not on this one: '{n}' failed, "
              f"{record.device.answers.get(n) or 'no answer'}" for n in record.device.failed]
    lines += [f"RELEASE-CHECK point={n} result={record.points.get(n, ('missing', ''))[0]}" for n in POINTS]
    phone = [str(n) for n in POINTS if record.points.get(n, ("", ""))[0] == "phone"]
    off = [str(n) for n in POINTS if record.points.get(n, ("", ""))[0] == "off"]
    if phone:
        lines.append(f"RELEASE-CHECK to be tested on the phone: {', '.join(phone)}")
    if off:
        lines.append(f"RELEASE-CHECK switched off in this build: {', '.join(off)}")
    as_51 = [str(n) for n in POINTS if record.points.get(n, ("", ""))[0] == "as-51"]
    if as_51:
        lines.append(f"RELEASE-CHECK not fixed, left as it is in build 51 on the person's word: {', '.join(as_51)}")
    lines += [f"RELEASE-CHECK later: {w}" for w in later]
    if why:
        lines += [f"RELEASE-CHECK refused: {w}" for w in why]
        lines.append(f"RELEASE-CHECK HOLD {record.sha[:9]}: {FOLDER}/{record.build}.md does not allow an upload "
                     f"({len(why)} reason(s) above)")
        return None, lines
    lines.append(f"RELEASE-CHECK SHIP {record.sha}: {FOLDER}/{record.build}.md, the person's list holds on a simulator"
                 + (f"; to be tested on the phone: {', '.join(phone)}" if phone else "")
                 + (f"; switched off: {', '.join(off)}" if off else "")
                 + (f"; not fixed, as build 51: {', '.join(as_51)}" if as_51 else ""))
    return record.sha, lines


# --- a record made from the bar's own logs --------------------------------------------------------------------------

NEW_LINE = re.compile(r'\bBAR journey=(\S+) result=(pass|fail) seed=(\S+) numbers=\S+ why="([^"]*)"')
OLD_LINE = re.compile(r"\bBAR-([a-z-]+) (pass|fail) (.*) \(seed (\S+); SIMULATOR\)")
HANGS = re.compile(r'SCREENS-HANGS result=\S+ over-250ms=\d+ longest-ms=(\d+) .*mac="([^"]*)"')
APP = re.compile(r"\bSTORM-APP ([0-9a-f]{40}) harness")
VERDICT = re.compile(r"\bBAR verdict (?:pass|fail) seed=(\S+) crashes=(\d+)")
WATCH_CRASHES = re.compile(r"\bBAR-SUMMARY .*\bwatch-crashes=(\d+)")


def cannot(journey: str, why: str) -> bool:
    """The bar itself says that this simulator could not measure the journey, for a reason that has its evidence here."""
    return journey in SIMULATOR_CANNOT and bool(SIMULATOR_CANNOT[journey].search(why)) and not LINK_DOWN.search(why)


def read_bar(texts: list[str], sha: str) -> tuple[dict[str, tuple[str, str]], int, list[str]]:
    """Per journey (pass only when every seed passed; not-measured only when no seed failed and the bar gave a reason in
    SIMULATOR_CANNOT; the reason of its first failure, first unmeasured seed or first pass), crashes, seeds."""
    found: dict[str, dict[str, tuple[str, str]]] = {}
    seeds: dict[str, int] = {}
    for text in texts:
        apps = set(APP.findall(text))
        if apps != {sha}:
            raise ValueError(f"a bar log is about {', '.join(sorted(a[:9] for a in apps)) or 'no commit'}, not {sha[:9]}")
        watch = WATCH_CRASHES.search(text)
        for seed, crashes in VERDICT.findall(text):
            seeds[seed] = int(crashes) + (int(watch[1]) if watch else 0)
        rows = NEW_LINE.findall(text) or [(j, r, s, w) for j, r, w, s in OLD_LINE.findall(text)]
        for journey, result, seed, why in rows:
            found.setdefault(journey, {})[seed] = (result, why)
    if not seeds:
        raise ValueError("no bar verdict in the log(s): the bar did not finish")
    results = {}
    for journey in JOURNEYS:
        rows = found.get(journey, {})
        lacking = sorted(set(seeds) - set(rows))
        fails = [f"seed {s}: {w}" for s, (r, w) in sorted(rows.items()) if r == "fail" and not cannot(journey, w)]
        unseen = [f"seed {s}: {w}" for s, (r, w) in sorted(rows.items()) if r == "fail" and cannot(journey, w)]
        if lacking:
            results[journey] = ("fail", f"no result for seed(s) {', '.join(lacking)}")
        elif fails:
            results[journey] = ("fail", f"{len(rows) - len(fails)}/{len(rows)} seeds passed; {fails[0]}")
        elif unseen:
            results[journey] = ("not-measured", f"{len(unseen)}/{len(rows)} seeds could not measure it; {unseen[0]}")
        else:
            results[journey] = ("pass", f"{len(rows)}/{len(rows)} seeds; {rows[sorted(rows)[0]][1]}")
    return results, sum(seeds.values()), sorted(seeds)


def speeds(texts: list[str], logs: list[str], sha: str) -> dict[str, release_speed.Speed]:
    """`logs`: the jobs that ran setup and the texting turns. What each failed on is the bar's own words, every seed's."""
    results, _, _ = read_bar(texts, sha)
    rows = [row for text in texts for row in NEW_LINE.findall(text) or [(j, r, s, w) for j, r, w, s in OLD_LINE.findall(text)]]
    whys = {j: (results[j][0], [w for n, r, _, w in rows if n == j and r == "fail"]) for j in release_speed.JOURNEYS}
    return release_speed.read(logs, sha, whys)


def setup_walk(texts: list[str], sha: str) -> str:
    """The record's `setup walk`, from the setup job's own lines (--setup-log): every walk of this commit reached Home
    and none was asked to download her mind though it was on the iPhone. `not read` without such a log."""
    walks = []
    for text in texts:
        if set(APP.findall(text)) != {sha}:
            raise ValueError(f"a setup log is not about {sha[:9]}")
        walks += [(home == "true", int(steps), bool(WALK_ASKED.search(text))) for home, steps in WALK_END.findall(text)]
    if not walks:
        return "not read"
    return (f"home={'true' if all(w[0] for w in walks) else 'false'} steps={min(w[1] for w in walks)} "
            f"asked-to-download={'yes' if any(w[2] for w in walks) else 'no'}")


def longest_hang(log: str | None) -> str:
    """The record's `longest hang`, which the next release's screens run is compared with (storm_hangs.py)."""
    found = HANGS.findall(Path(log).read_text(encoding="utf-8", errors="replace")) if log else []
    return f"{found[-1][0]} ms on {found[-1][1]}" if found else "not measured"


def draft(a: argparse.Namespace, records: list[Record]) -> str:
    texts, speed_logs = ([Path(p).read_text(encoding="utf-8", errors="replace") for p in paths] for paths in (a.bar_log, a.speed_log))
    results, crashes, seeds = read_bar(texts, a.sha)
    speed = release_speed.table(speeds(texts, speed_logs, a.sha)) if speed_logs else "(not measured: draft reads it with --speed-log)"
    last = previous(Record(a.build, {}, {}), records)
    rows = "\n".join(f"| {j} | {results[j][0]} | {last.journeys.get(j, '-') if last else '-'} | "
                     f"{results[j][1].replace('|', '/')} |" for j in JOURNEYS)
    points = "\n".join(f"| {n} | not-tested | |" for n in POINTS)
    return f"""# Build {a.build}

- build: {a.build}
- sha: {a.sha}
- gate exit: {a.gate_exit}
- Compile run: {a.compile_run}
- bar run: {a.bar_run}
- seeds: {', '.join(seeds)}
- crashes: {crashes}
- screens run: {a.screens_run}
- use run: {a.use_run}
- setup walk: {setup_walk([Path(p).read_text(encoding="utf-8", errors="replace") for p in a.setup_log], a.sha)}
- longest hang: {longest_hang(a.screens_log)}
- known failing: 
- not measured: 
- verdict: PENDING
- reviewer: 

## Product bar (simulator)

| journey | result | last release{f' ({last.build})' if last else ''} | numbers |
|---|---|---|---|
{rows}

## The person's list

One row a point (docs/briefs/build-52.md): `pass`, `fail`, `not-tested`, `phone` (4 and 5 only: to be tested on the
phone), `off` (7 only: its feature is switched off) or `as-51` (2 only: not fixed, left as it is in build 51 on the
person's word), and what shows it.

| point | result | evidence |
|---|---|---|
{points}

## Speed

{speed}

## Device

{release_device.section(Path(a.checkup).read_text(encoding="utf-8") if a.checkup else None, a.checkup_shared)}
## Release-QA

(the reviewer's reasons)

## What's new

## What was checked

## Known broken
"""


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo", type=Path, default=ROOT)
    sub = ap.add_subparsers(dest="command", required=True)
    c = sub.add_parser("check")
    c.add_argument("--head", default="HEAD")
    d = sub.add_parser("draft")
    d.add_argument("--build", type=int, required=True)
    d.add_argument("--sha", required=True)
    d.add_argument("--bar-log", nargs="+", required=True)
    d.add_argument("--screens-log")
    d.add_argument("--speed-log", nargs="*", default=[], help="logs of the jobs product-bar first-run and texting-N")
    d.add_argument("--setup-log", nargs="*", default=[], help="logs of the jobs that walked setup (point 3)")
    d.add_argument("--checkup", help="the newest checkup report the person shared, as text")
    d.add_argument("--checkup-shared", default="", help="the day it came, 2026-12-23")
    for name in ("--bar-run", "--screens-run", "--compile-run", "--gate-exit", "--use-run"):
        d.add_argument(name, default="")
    a = ap.parse_args(argv)
    if a.command == "draft":
        try:
            print(draft(a, load(a.repo / FOLDER)), end="")
        except ValueError as error:
            print(f"RELEASE-DRAFT {error}", file=sys.stderr)
            return 1
        return 0
    sha, lines = check(a.repo, a.head)
    print("\n".join(lines))
    if sha is None:
        return 1
    out = os.environ.get("GITHUB_OUTPUT")
    if out:
        with open(out, "a") as f:
            f.write(f"sha={sha}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
