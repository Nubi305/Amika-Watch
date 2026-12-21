#!/usr/bin/env python3
"""crash-watch: the crashes testers share from TestFlight, symbolicated, grouped and kept as GitHub issues.

    python3 .github/scripts/crash_watch.py <bundle id> <key id> <issuer id> <.p8 path> [--newest N] [--issues MODE]

1. Intake: the newest shared crashes from App Store Connect (asc_crashes.py; TFCRASH- lines as the reader prints).
2. Symbols: each crash's build number is the TestFlight run that uploaded it (testflight.yml sets the build number to
   its run number); that run's dSYM artifacts are fetched and each own frame is symbolicated when a dSYM's UUID equals
   the crashed image's (crash_symbols.py). Otherwise the frame keeps the crash log's text and the line says why.
3. Groups: one signature per crash: the exception type plus the top 3 frames in the app's own images (names without
   offsets, addresses or lines). Counted per signature and per build.
4. Issues (label `crash`): a new signature opens one issue titled with the signature; a known one gets a comment with
   the new count and builds (a closed one is reopened). The issue holds the frames, builds, counts, device families
   and OS versions, never a name, an address, a device's name, an identifier or the tester's words: only that the
   tester added a comment.
5. Done: an open issue closes itself once a newer build has been on TestFlight for 3 days with no crash of that
   signature from it or any later build.

--issues dry-run (default) reads GitHub and prints what it would write; apply writes; off leaves GitHub alone.
The job log and the issues are public. Standard library and openssl only.
"""
from __future__ import annotations

import hashlib
import io
import json
import os
import re
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request
import zipfile
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from pathlib import Path

import asc_crashes
import crash_symbols

P = asc_crashes.PREFIX
LABEL = "crash"
QUIET_DAYS = 3
KEY_MARK = re.compile(r"<!-- tfcrash-key: ([0-9a-f]{12}) -->")
STATE_MARK = re.compile(r"<!-- tfcrash-state: (\{.*?\}) -->", re.S)


@dataclass
class Report:
    number: int
    created: str
    build: str
    family: str
    os: str
    commented: bool
    crash: asc_crashes.Crash | None
    symbols_note: str = ""
    symbols_status: str = ""   # dsym (UUID matched), mismatch (approximate), apple (no dSYM), none


@dataclass
class Group:
    key: str
    title: str
    tag: str = "other"
    reports: list[Report] = field(default_factory=list)


# ---- intake -------------------------------------------------------------------------------------------------------

def collect(get, bundle_id: str, newest: int) -> tuple[str | None, list[Report], list[dict]]:
    """(app id, reports newest first, the app's builds). get(path) is App Store Connect's GET."""
    q = urllib.parse.quote
    apps = get(f"/v1/apps?filter[bundleId]={q(bundle_id)}&fields[apps]=bundleId").get("data", [])
    app = next((a for a in apps if a.get("attributes", {}).get("bundleId") == bundle_id), None)
    if app is None:
        return None, [], []
    page = get(f"/v1/apps/{q(app['id'])}/betaFeedbackCrashSubmissions?sort=-createdDate&limit={int(newest)}"
               f"&fields[betaFeedbackCrashSubmissions]={asc_crashes.SUBMISSION_FIELDS}&include=build&fields[builds]=version")
    builds = {b.get("id"): (b.get("attributes") or {}).get("version") for b in page.get("included", [])
              if b.get("type") == "builds"}
    reports = []
    for number, sub in enumerate(page.get("data", [])[:newest], 1):
        a = sub.get("attributes") or {}
        ref = ((sub.get("relationships") or {}).get("build") or {}).get("data") or {}
        try:
            log = get(f"/v1/betaFeedbackCrashSubmissions/{q(sub['id'])}/crashLog?fields[betaCrashLogs]=logText")
            crash = asc_crashes.parse_crash(((log.get("data") or {}).get("attributes") or {}).get("logText") or "")
        except asc_crashes.ApiError:
            crash = None
        reports.append(Report(number, str(a.get("createdDate") or "?"), str(builds.get(ref.get("id")) or "?"),
                              str(a.get("deviceFamily") or "?"), str(a.get("osVersion") or "?"),
                              bool((a.get("comment") or "").strip()), crash))
    shipped = get(f"/v1/builds?filter[app]={q(app['id'])}&sort=-uploadedDate&limit=50"
                  "&fields[builds]=version,uploadedDate,processingState").get("data", [])
    return app["id"], reports, [b.get("attributes") or {} for b in shipped]


# ---- symbols ------------------------------------------------------------------------------------------------------

_UNSYMBOLICATED = re.compile(r"^0x[0-9a-fA-F]+ \+ \d+$|^\+\d+$")


def symbolicate(report: Report, dsyms: list[crash_symbols.Dsym] | None, tool, why_none: str = "") -> None:
    """Names the report's own frames from a matching dSYM; says plainly when it could not."""
    crash = report.crash
    if crash is None:
        return
    own = [f for f in crash.frames if f.own]
    if not own:
        report.symbols_note, report.symbols_status = "no frame in the app's own code", "none"
        return
    if not dsyms:
        report.symbols_note = f"as in Apple's log: {why_none or f'no dSYM for build {report.build}'}"
        report.symbols_status = "apple"
        return
    if tool is None:
        report.symbols_note = "as in Apple's log: no symbolizer (atos or llvm-symbolizer) on this runner"
        return
    done, missing = 0, set()
    by_image: dict[str, list] = {}
    for f in own:
        by_image.setdefault(f.image, []).append(f)
    for name, frames in by_image.items():
        image = crash.images.get(name)
        hit = crash_symbols.match(dsyms, image.uuid) if image else None
        if not hit or image.load is None:
            missing.add(name)
            continue
        dsym, sl = hit
        wanted = [f for f in frames if f.address is not None]
        names = crash_symbols.symbolize(tool, dsym, sl, image.load, [f.address for f in wanted])
        for f, n in zip(wanted, names):
            if n:
                f.symbol, done = f"{n} [dSYM]", done + 1
    notes = []
    if done:
        notes.append(f"{done} frame(s) from build {report.build}'s dSYM (UUID matched)")
    report.symbols_status = "mismatch" if missing else "dsym"
    if missing:
        notes.append(f"symbols approximate: no dSYM of build {report.build} has the UUID of {', '.join(sorted(missing))}: those frames "
                     f"are as in Apple's log, not symbolicated here ({len(dsyms)} dSYM(s) checked)")
    report.symbols_note = "; ".join(notes) or "the symbolizer named no frame"


def mark_unsymbolicated(report: Report) -> None:
    if report.crash:
        for f in report.crash.frames:
            if f.own and _UNSYMBOLICATED.match(f.symbol.strip()):
                f.symbol += " (not symbolicated)"


# ---- groups -------------------------------------------------------------------------------------------------------

def _function(frame: asc_crashes.Frame) -> str:
    s = frame.symbol.replace(" [dSYM]", "").replace(" (not symbolicated)", "")
    match = re.match(r"^0x[0-9a-fA-F]+ \+ (\d+)$", s.strip())
    if match:
        return f"{frame.image}+{match.group(1)}"
    s = re.sub(r"\s*\([^()]*:\d+\)\s*$", "", s)          # (File.swift:12)
    s = re.sub(r"\s*\(/?<compiler-generated>(:\d+)?\)\s*$", "", s)
    s = re.sub(r"\s*\+\s*\d+\s*$", "", s)                 # + 40
    return s.strip() or frame.image


def pattern(crash: asc_crashes.Crash | None) -> str:
    """The kind of crash, from the person's crash research: the tag in the issue's title."""
    if crash is None:
        return "unreadable"
    symbols = " ".join(f.symbol for f in crash.frames)
    words = " ".join([crash.exception, crash.codes, crash.signal, crash.subtype] + crash.reasons + crash.info)
    if "dispatch_assert_queue_fail" in symbols and re.search(r"swift_task_isCurrentExecutor|_swift_task_checkIsolated", symbols):
        return "Swift isolation trap"
    if crash.form == "jetsam" or "Jetsam" in crash.exception:
        return "memory kill"
    if re.search(r"0x8badf00d|\b2343432205\b", words, re.I) or re.search(r"\bwatchdog\b", words, re.I):
        return "watchdog"
    if "EXC_BAD_ACCESS" in crash.exception:
        return "bad access"
    if "EXC_BREAKPOINT" in crash.exception and re.search(
            r"swift_runtimeFailure|assertionFailure|_assertionFailure|fatalError|preconditionFailure|Swift runtime failure",
            symbols + " " + words):
        return "Swift runtime failure"
    if re.search(r"objc_exception_throw|__cxa_throw|std::terminate|__exceptionPreprocess", symbols) or \
            re.search(r"NSException|C\+\+ exception|\*\*\* Terminating app", words) or crash.label == "exception backtrace":
        return "C++/ObjC exception"
    return "other"


def signature(crash: asc_crashes.Crash | None) -> str:
    if crash is None:
        return "crash log not readable"
    exception = re.sub(r"\s+", " ", crash.exception).strip() or "?"
    top = [_function(f) for f in crash.frames if f.own][:3]
    if crash.form == "jetsam":
        return f"{exception} | {crash.process or '?'} (no stack)"
    return " | ".join([exception] + (top or ["no frame in the app's own code"]))


def group(reports: list[Report]) -> list[Group]:
    groups: dict[str, Group] = {}
    for r in reports:
        sig = asc_crashes.scrub(signature(r.crash))
        key = hashlib.sha256(sig.encode()).hexdigest()[:12]
        groups.setdefault(key, Group(key, sig, pattern(r.crash))).reports.append(r)
    return list(groups.values())


# ---- issues -------------------------------------------------------------------------------------------------------

def _crash_id(r: Report) -> str:
    """A crash's mark in the issue's state: a hash, so no time of day is kept in the public issue."""
    return hashlib.sha256(f"{r.build}@{r.created}".encode()).hexdigest()[:16]


def _bnum(b: str) -> int:
    return int(b) if str(b).isdigit() else -1


_DEVICE_CODE = re.compile(r"\b(?=[A-Z0-9]*\d)(?=[A-Z0-9]*[A-Z])[A-Z0-9]{10,12}\b")  # a team id, a serial


_DATE_TIME = re.compile(r"(\d{4}-\d{2}-\d{2})[ T]\d{1,2}:\d{2}(:\d{2})?(\.\d+)?\s*(Z|[+-]\d{2}:?\d{2})?")
_TIME = re.compile(r"\b\d{1,2}:\d{2}:\d{2}(\.\d+)?\b")
_HEX_ID = re.compile(r"\b(?=[0-9a-fA-F]*\d)(?=[0-9a-fA-F]*[a-fA-F])[0-9a-fA-F]{12,}\b")  # an opaque id (a cohort's)


def issue_scrub(text: str) -> str:
    """The reader's scrub, then anything shaped like a team id or a serial number, and any time of day (a date keeps
    its day only): an issue is public for good."""
    text = _HEX_ID.sub("<id>", _DEVICE_CODE.sub("<id>", asc_crashes.scrub(text)))
    return _TIME.sub("<time>", _DATE_TIME.sub(r"\1", text))


def _day(when: str) -> str:
    """A crash's day only (never the time of day)."""
    m = re.match(r"(\d{4}-\d{2}-\d{2})", when or "")
    return m.group(1) if m else "?"


_OS_NAMES = {"IPHONE": "iOS", "IPAD": "iPadOS", "APPLE_WATCH": "watchOS", "APPLE_TV": "tvOS", "MAC": "macOS",
             "VISION": "visionOS"}


def _device(r: Report) -> str:
    """The model family and OS version only (IPHONE iOS 27.2.1): generic, needed to reproduce, nothing finer."""
    family = r.family if re.fullmatch(r"[A-Z_]{2,20}", r.family or "") else ""
    version = r.os if re.fullmatch(r"\d{1,3}(\.\d{1,3}){0,2}", r.os or "") else ""
    if not family:
        return ""
    return f"{family} {_OS_NAMES.get(family, 'OS')} {version}".strip() if version else family


def issue_body(g: Group, state: dict) -> str:
    """Only the signature, its kind, the crashed thread's top frames, builds and versions, the count, the first and
    last day, and the device model families with their OS versions: nothing else from the crash log or the device."""
    newest = g.reports[0]
    builds, versions = state["builds"], state.get("versions", {})
    total = sum(builds.values())
    lines = [f"**Crash signature:** `{g.title}`", f"**Kind:** {g.tag}", ""]
    if state.get("approximate"):
        lines += ["**Symbols approximate:** no dSYM of the build matched the crashed binary's UUID, so the app's "
                  "frames are as Apple's log names them (or only addresses), not checked against the build.", ""]
    if g.tag == "memory kill":
        lines += ["A memory kill (Jetsam) report has no stack: iOS ended the app for memory.", ""]
    lines += ["Opened and kept up to date by crash-watch (`.github/workflows/crash-watch.yml`) from crashes testers "
              "shared through TestFlight (docs/TESTFLIGHT_CRASHES.md). Only the signature, frames, builds, counts, "
              "days and device families with OS versions are kept here.", "",
              "| Build | Version | Crashes |", "|---|---|---|"]
    lines += [f"| {b} | {versions.get(b) or '?'} | {builds[b]} |" for b in sorted(builds, key=_bnum)]
    lines += ["", f"**Total:** {total}. **First seen:** {state.get('first', '?')}. **Last seen:** {state.get('last', '?')}.",
              f"**Devices:** {', '.join(sorted(state.get('devices', []))) or '?'}."]
    if newest.crash:
        c = newest.crash
        lines += ["", f"### Crashed thread (newest crash, build {newest.build})", "", "```",
                  f"exception={c.exception}" + (f" signal={c.signal}" if c.signal else "")]
        lines += [f"  {f.index} {f.image} {f.symbol}" for f in c.frames[:15]]
        if not c.frames:
            lines.append(f"  ({c.label})")
        lines += ["```", "", f"Symbols: {newest.symbols_note or 'as in Apple log'}"]
    # The markers are ours (hashes, build numbers, versions, days), added after the scrub so the hashes stay whole.
    return issue_scrub("\n".join(lines)) + "\n\n" + "\n".join(
        [f"<!-- tfcrash-key: {g.key} -->", f"<!-- tfcrash-state: {json.dumps(state, sort_keys=True)} -->"])


def _state_of(issue: dict) -> dict:
    m = STATE_MARK.search(issue.get("body") or "")
    try:
        state = json.loads(m.group(1)) if m else {}
    except ValueError:
        state = {}
    state.setdefault("seen", []); state.setdefault("builds", {}); state.setdefault("versions", {})
    state.setdefault("devices", [])
    return state


def plan_issues(groups: list[Group], issues: list[dict], shipped: list[dict], now: datetime) -> list[dict]:
    """The writes to make, each {action, number?, title, body?, comment?, state?}; no write happens here."""
    by_key = {}
    for issue in issues:
        m = KEY_MARK.search(issue.get("body") or "")
        if m and "pull_request" not in issue:
            by_key.setdefault(m.group(1), issue)
    actions = []
    for g in groups:
        issue = by_key.get(g.key)
        state = _state_of(issue) if issue else {"seen": [], "builds": {}, "versions": {}, "devices": []}
        new = [r for r in g.reports if _crash_id(r) not in state["seen"]]
        if issue and not new:
            continue
        for r in new:
            if not re.fullmatch(r"[0-9A-Za-z.\-]{1,20}", r.build or ""):
                r.build = "?"
            state["seen"].append(_crash_id(r))
            state["builds"][r.build] = state["builds"].get(r.build, 0) + 1
            if r.crash and re.fullmatch(r"[0-9A-Za-z][0-9A-Za-z.\-]{0,19}", r.crash.version or ""):
                state.setdefault("versions", {})[r.build] = r.crash.version
            device = _device(r)
            if device and device not in state.setdefault("devices", []):
                state["devices"].append(device)
            day = _day(r.created)
            if day != "?":
                state["first"] = min(state.get("first", day), day)
                state["last"] = max(state.get("last", day), day)
            if r.symbols_status == "mismatch":
                state["approximate"] = True
        state["seen"] = state["seen"][-300:]
        body = issue_body(g, state)
        title = issue_scrub(f"[{g.tag}] {g.title}")
        title = title if len(title) <= 240 else title[:237] + "..."
        if issue is None:
            actions.append({"action": "open", "title": title, "body": body, "new": len(new)})
            continue
        builds = ", ".join(sorted({r.build for r in new}, key=_bnum))
        total = sum(state["builds"].values())
        comment = f"{len(new)} new crash(es) with this signature from build {builds}; {total} in all."
        if issue.get("state") == "closed":
            comment = f"It came back: {comment} Reopened."
        actions.append({"action": "reopen" if issue.get("state") == "closed" else "comment",
                        "number": issue["number"], "title": title, "body": body, "comment": comment, "new": len(new)})
    touched = {a.get("number") for a in actions}
    valid = [(_bnum(b.get("version")), b.get("uploadedDate")) for b in shipped if b.get("processingState") == "VALID"]
    for key, issue in by_key.items():
        if issue.get("state") != "open" or issue["number"] in touched:
            continue
        state = _state_of(issue)
        newest_crash_build = max((_bnum(b) for b in state["builds"]), default=-1)
        if newest_crash_build < 0:
            continue
        quiet = []
        for number, uploaded in valid:
            if number <= newest_crash_build or not uploaded:
                continue
            try:
                when = datetime.fromisoformat(uploaded.replace("Z", "+00:00"))
            except ValueError:
                continue
            if now - when >= timedelta(days=QUIET_DAYS):
                quiet.append(number)
        if quiet:
            b = min(quiet)
            actions.append({"action": "close", "number": issue["number"], "title": issue.get("title", ""),
                            "comment": f"Build {b} has been on TestFlight for {QUIET_DAYS} days or more and no crash "
                                       f"with this signature came from it or any later build: closing. It reopens if "
                                       f"the crash comes back."})
    return actions


def apply_issues(actions: list[dict], gh) -> list[str]:
    """Makes the writes; gh(method, path, body) is GitHub's REST API for this repository."""
    lines = []
    if any(a["action"] == "open" for a in actions):
        try:
            gh("GET", f"/labels/{LABEL}", None)
        except GitHubError as error:
            if error.status != 404:
                raise
            gh("POST", "/labels", {"name": LABEL, "color": "b60205",
                                   "description": "A crash shared from TestFlight (crash-watch)"})
    for a in actions:
        if a["action"] == "open":
            made = gh("POST", "/issues", {"title": a["title"], "body": a["body"], "labels": [LABEL]})
            lines.append(f"{P}ISSUE opened #{made.get('number')} ({a['new']} crash(es)): {a['title']}")
        elif a["action"] in ("comment", "reopen"):
            patch = {"body": a["body"]}
            if a["action"] == "reopen":
                patch["state"] = "open"
            gh("PATCH", f"/issues/{a['number']}", patch)
            gh("POST", f"/issues/{a['number']}/comments", {"body": a["comment"]})
            lines.append(f"{P}ISSUE {'reopened' if a['action'] == 'reopen' else 'commented'} #{a['number']}: {a['comment']}")
        elif a["action"] == "close":
            gh("POST", f"/issues/{a['number']}/comments", {"body": a["comment"]})
            gh("PATCH", f"/issues/{a['number']}", {"state": "closed", "state_reason": "completed"})
            lines.append(f"{P}ISSUE closed #{a['number']}: {a['comment']}")
    return lines or [f"{P}ISSUE nothing to write"]


def describe(actions: list[dict]) -> list[str]:
    out = []
    for a in actions:
        if a["action"] == "open":
            out.append(f"{P}ISSUE would open ({a['new']} crash(es)): {a['title']}")
        elif a["action"] in ("comment", "reopen"):
            out.append(f"{P}ISSUE would {a['action']} #{a['number']}: {a['comment']}")
        if a["action"] != "close":
            out.append(f"{P}ISSUE-TITLE {a['title']}")
            out += [f"{P}ISSUE-BODY | {line}" for line in a["body"].split("\n")]
        else:
            out.append(f"{P}ISSUE would close #{a['number']}: {a['comment']}")
    return out or [f"{P}ISSUE nothing to write"]


# ---- the whole loop -----------------------------------------------------------------------------------------------

def run(bundle_id: str, asc_get, gh, dsyms_for, tool, now: datetime, newest: int = 50, mode: str = "dry-run",
        frames: int = 25) -> tuple[int, list[str]]:
    """(exit code, lines). dsyms_for(build) -> (list of Dsym, why none)."""
    app, reports, shipped = collect(asc_get, bundle_id, newest)
    if app is None:
        return 1, [f"{P}ERROR no app record for this bundle ID in this team"]
    if not reports:
        lines = [f"{P}NONE no crash shared from TestFlight for this app"]
        reports_groups: list[Group] = []
    else:
        lines = [f"{P}COUNT {len(reports)} newest shared crash(es)"]
        cache: dict[str, tuple] = {}
        for r in reports:
            if r.build not in cache:
                cache[r.build] = dsyms_for(r.build)
            dsyms, why = cache[r.build]
            symbolicate(r, dsyms, tool, why)
            mark_unsymbolicated(r)
            lines.append(asc_crashes.scrub(f"{P}{r.number} build={r.build} when={r.created} device={r.family} "
                                           f"os={r.os}"))
            body = asc_crashes.render(r.crash, frames) if r.crash else ["crash log not served or empty"]
            lines += [f"{P}{r.number} {l}" for l in body]
            lines.append(f"{P}{r.number} symbols: {asc_crashes.scrub(r.symbols_note or '-')}")
            lines.append(f"{P}{r.number} comment: {'the tester added one (not printed)' if r.commented else 'none'}")
        reports_groups = group(reports)
        for g in reports_groups:
            per_build = ", ".join(f"{b}:{sum(1 for r in g.reports if r.build == b)}"
                                  for b in sorted({r.build for r in g.reports}, key=_bnum))
            lines.append(f"{P}SIG {g.key} [{g.tag}] count={len(g.reports)} builds={per_build} {g.title}")
    if mode == "off":
        return 0, lines
    issues = []
    page = 1
    while True:
        batch = gh("GET", f"/issues?labels={LABEL}&state=all&per_page=100&page={page}", None)
        issues += batch if isinstance(batch, list) else []
        if not isinstance(batch, list) or len(batch) < 100 or page >= 10:
            break
        page += 1
    actions = plan_issues(reports_groups, issues, shipped, now)
    lines += apply_issues(actions, gh) if mode == "apply" else describe(actions)
    return 0, [issue_scrub(l) for l in lines]  # the job log is public too: the same scrub as an issue


# ---- a folder of reports ---------------------------------------------------------------------------------------

REPORT_SUFFIXES = {".ips", ".crash", ".json", ".txt", ".synced"}


def run_dir(folder: Path, dsym_dir: Path | None, tool, frames: int = 25) -> tuple[int, list[str]]:
    """Reports pulled from the iPhone (or saved by the app): the app's crashes only, symbolicated with the dSYMs in
    dsym_dir, grouped by signature. File names are never printed (they can hold a device's name)."""
    if not folder.is_dir():
        return 2, [f"{P}ERROR no folder {folder.name or folder}"]
    dsyms = crash_symbols.find_dsyms(dsym_dir) if dsym_dir and dsym_dir.is_dir() else []
    why = "" if dsyms else ("no dSYM in the --dsym folder" if dsym_dir else "no --dsym folder given")
    reports, skipped = [], 0
    for path in sorted(p for p in folder.rglob("*") if p.is_file() and p.suffix.lower() in REPORT_SUFFIXES):
        try:
            if path.stat().st_size > 20 * 1024 * 1024:
                skipped += 1
                continue
            text = path.read_text(errors="replace")
        except OSError:
            skipped += 1
            continue
        for crash in asc_crashes.parse_all(text):
            if crash.form != "metrickit" and not asc_crashes._is_ours(crash.process):
                continue  # another app's report
            reports.append(Report(len(reports) + 1, crash.when or "?", crash.build or "?", "?",
                                  crash.os_line or "?", False, crash))
    if not reports:
        return 0, [f"{P}NONE no report of the app in the folder" + (f" ({skipped} unreadable)" if skipped else "")]
    lines = [f"{P}COUNT {len(reports)} report(s) of the app in the folder"]
    for r in reports:
        symbolicate(r, dsyms, tool, why)
        mark_unsymbolicated(r)
        lines.append(f"{P}{r.number} build={r.build} when={r.created} form={r.crash.form}")
        lines += [f"{P}{r.number} {l}" for l in asc_crashes.render(r.crash, frames)]
        lines.append(f"{P}{r.number} symbols: {r.symbols_note or '-'}")
    for g in group(reports):
        per_build = ", ".join(f"{b}:{sum(1 for r in g.reports if r.build == b)}"
                              for b in sorted({r.build for r in g.reports}, key=_bnum))
        lines.append(f"{P}SIG {g.key} [{g.tag}] count={len(g.reports)} builds={per_build} {g.title}")
    return 0, [issue_scrub(l) for l in lines]  # the job log is public too: the same scrub as an issue


# ---- GitHub -------------------------------------------------------------------------------------------------------

class GitHubError(Exception):
    def __init__(self, status: int):
        super().__init__(str(status))
        self.status = status


def github(repo: str, token: str):
    def call(method: str, path: str, body: dict | None):
        url = path if path.startswith("https://") else f"https://api.github.com/repos/{repo}{path}"
        data = None if body is None else json.dumps(body).encode()
        request = urllib.request.Request(url, data=data, method=method, headers={
            "Authorization": f"Bearer {token}", "Accept": "application/vnd.github+json",
            "X-GitHub-Api-Version": "2022-11-28", "Content-Type": "application/json"})
        if path.endswith("/zip"):
            # An artifact's zip: GitHub answers with a redirect to storage that must be fetched without the token.
            class NoRedirect(urllib.request.HTTPRedirectHandler):
                def redirect_request(self, *a, **k):
                    return None
            try:
                urllib.request.build_opener(NoRedirect).open(request, timeout=120)
                raise GitHubError(0)
            except urllib.error.HTTPError as error:
                if error.code not in (301, 302, 303, 307, 308) or not error.headers.get("Location"):
                    raise GitHubError(error.code) from None
                with urllib.request.urlopen(error.headers["Location"], timeout=300) as response:
                    return response.read()
        try:
            with urllib.request.urlopen(request, timeout=120) as response:
                raw = response.read()
                if response.headers.get("Content-Type", "").startswith("application/json"):
                    return json.loads(raw) if raw else {}
                return raw
        except urllib.error.HTTPError as error:
            raise GitHubError(error.code) from None
    return call


def dsyms_from_runs(gh, workdir: Path, workflow: str = "testflight.yml"):
    """dsyms_for(build): the dSYMs in the artifacts of the TestFlight run whose run number is the build number."""
    runs: list[dict] = []
    for page in range(1, 6):
        batch = gh("GET", f"/actions/workflows/{workflow}/runs?per_page=100&page={page}", None).get("workflow_runs", [])
        runs += batch
        if len(batch) < 100:
            break

    def dsyms_for(build: str):
        run = next((r for r in runs if str(r.get("run_number")) == str(build)), None)
        if run is None:
            return [], f"no {workflow} run numbered {build} (the build number is that run's number)"
        arts = gh("GET", f"/actions/runs/{run['id']}/artifacts?per_page=100", None).get("artifacts", [])
        arts = [a for a in arts if "dsym" in str(a.get("name", "")).lower()]
        if not arts:
            return [], f"run for build {build} kept no dSYM artifact"
        if all(a.get("expired") for a in arts):
            return [], f"build {build}'s dSYM artifacts have expired"
        found = []
        for a in arts:
            if a.get("expired"):
                continue
            raw = gh("GET", f"/actions/artifacts/{a['id']}/zip", None)
            target = workdir / f"build-{build}" / str(a["id"])
            target.mkdir(parents=True, exist_ok=True)
            with zipfile.ZipFile(io.BytesIO(raw)) as z:
                for member in z.namelist():
                    dest = (target / member).resolve()
                    if not str(dest).startswith(str(target.resolve())):
                        continue  # a path outside the folder is skipped
                    if member.endswith("/"):
                        continue
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    dest.write_bytes(z.read(member))
            found += crash_symbols.find_dsyms(target)
        return found, ("" if found else f"build {build}'s dSYM artifact holds no readable dSYM")
    return dsyms_for


def main(argv: list[str]) -> int:
    args, newest, mode = [], 50, "dry-run"
    it = iter(argv)
    for a in it:
        if a == "--newest":
            newest = int(next(it))
        elif a == "--issues":
            mode = next(it)
        else:
            args.append(a)
    if len(args) != 4 or mode not in ("dry-run", "apply", "off"):
        print("usage: crash_watch.py <bundle id> <key id> <issuer id> <.p8 path> [--newest N] [--issues dry-run|apply|off]")
        return 2
    import asc_check
    bundle_id, key_id, issuer, key_path = args
    bearer = asc_check.token(key_path, key_id, issuer)
    repo, token = os.environ.get("GITHUB_REPOSITORY", ""), os.environ.get("GITHUB_TOKEN", "")
    if not repo or not token:
        print(f"{P}ERROR GITHUB_REPOSITORY and GITHUB_TOKEN are needed")
        return 2
    gh = github(repo, token)
    with tempfile.TemporaryDirectory() as work:
        try:
            code, lines = run(bundle_id, lambda p: asc_crashes.http_get(p, bearer), gh,
                              dsyms_from_runs(gh, Path(work)), crash_symbols.symbolizer(),
                              datetime.now(timezone.utc), newest, mode)
        except asc_crashes.ApiError as error:
            print(f"{P}ERROR App Store Connect refused a request: {error.status} {' '.join(error.codes)}".rstrip())
            return 1
        except GitHubError as error:
            print(f"{P}ERROR GitHub refused a request: {error.status}")
            return 1
    print("\n".join(lines))
    return code


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
