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
MAX_OPENS = 3   # new issues per run at most; the rest are named in the log and open on a later run
BOT_LOGINS = {"github-actions[bot]"}   # only issues the workflow itself wrote are read as crash-watch's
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
    sid: str = ""              # App Store Connect's submission id: hashed into the issue's state, never printed


@dataclass
class Group:
    key: str
    title: str
    tag: str = "other"
    reports: list[Report] = field(default_factory=list)


# ---- intake -------------------------------------------------------------------------------------------------------

BUILD_SHAPE = r"[0-9A-Za-z][0-9A-Za-z.\-]{0,19}"
WHEN_SHAPE = re.compile(r"\d{4}-\d{2}-\d{2}([ T]\d{1,2}:\d{2}(:\d{2})?(\.\d+)?\s*(Z|[+-]\d{2}:?\d{2})?)?")


def _build(value) -> str:
    """A build number as App Store Connect or the log gives it, or '?' (checked once, so a crash's id never moves)."""
    return str(value) if value is not None and re.fullmatch(BUILD_SHAPE, str(value)) else "?"


def _when(value) -> str:
    """A crash's date and time when it has that shape, else '?'. Printed only through the log's scrub (the day)."""
    value = str(value or "").strip()
    return value if WHEN_SHAPE.fullmatch(value) else "?"


def collect(get, bundle_id: str, newest: int) -> tuple[str | None, list[Report], list[dict], int]:
    """(app id, reports newest first, the app's builds, logs skipped as unreadable). get(path) is App Store Connect's
    GET. A log no parser can read is skipped and counted; the others are still read."""
    q = urllib.parse.quote
    apps = get(f"/v1/apps?filter[bundleId]={q(bundle_id)}&fields[apps]=bundleId").get("data", [])
    app = next((a for a in apps if a.get("attributes", {}).get("bundleId") == bundle_id), None)
    if app is None:
        return None, [], []
    page = get(f"/v1/apps/{q(app['id'])}/betaFeedbackCrashSubmissions?sort=-createdDate&limit={int(newest)}"
               f"&fields[betaFeedbackCrashSubmissions]={asc_crashes.SUBMISSION_FIELDS}&include=build&fields[builds]=version")
    builds = {b.get("id"): (b.get("attributes") or {}).get("version") for b in page.get("included", [])
              if b.get("type") == "builds"}
    reports, skipped = [], 0
    for sub in page.get("data", [])[:newest]:
        if not isinstance(sub, dict):
            skipped += 1
            continue
        a = sub.get("attributes") or {}
        ref = ((sub.get("relationships") or {}).get("build") or {}).get("data") or {}
        try:
            log = get(f"/v1/betaFeedbackCrashSubmissions/{q(str(sub.get('id')))}/crashLog?fields[betaCrashLogs]=logText")
            crash = asc_crashes.parse_crash(((log.get("data") or {}).get("attributes") or {}).get("logText") or "")
        except asc_crashes.ApiError:
            crash = None
        except Exception:  # a log in a shape no parser expects: skipped and counted, the others still read
            skipped += 1
            continue
        reports.append(Report(len(reports) + 1, _when(a.get("createdDate")), _build(builds.get(ref.get("id"))),
                              str(a.get("deviceFamily") or "?"), str(a.get("osVersion") or "?"),
                              bool((a.get("comment") or "").strip()), crash, sid=str(sub.get("id") or "")))
    shipped = get(f"/v1/builds?filter[app]={q(app['id'])}&sort=-uploadedDate&limit=50"
                  "&fields[builds]=version,uploadedDate,processingState").get("data", [])
    return app["id"], reports, [b.get("attributes") or {} for b in shipped], skipped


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
        notes.append(f"symbols approximate: no dSYM of build {report.build} has the UUID of "
                     f"{', '.join(sorted(asc_crashes.pub_image(m) for m in missing))}: those frames "
                     f"are as in Apple's log, not symbolicated here ({len(dsyms)} dSYM(s) checked)")
    report.symbols_note = "; ".join(notes) or "the symbolizer named no frame"


def mark_unsymbolicated(report: Report) -> None:
    if report.crash:
        for f in report.crash.frames:
            if f.own and _UNSYMBOLICATED.match(f.symbol.strip()):
                f.symbol += " (not symbolicated)"


# ---- groups -------------------------------------------------------------------------------------------------------

def _function(frame: asc_crashes.Frame) -> str:
    image = asc_crashes.pub_image(frame.image)
    s = asc_crashes.pub_symbol(frame.symbol)
    if s == asc_crashes.SYMBOL_HIDDEN:
        return f"{image} <symbol not shown>"
    s = s.replace(" [dSYM]", "").replace(" (not symbolicated)", "")
    match = re.match(r"^0x[0-9a-fA-F]+ \+ (\d+)$", s.strip())
    if match:
        return f"{image}+{match.group(1)}"
    s = re.sub(r"\s*\([^()]*:\d+\)\s*$", "", s)          # (File.swift:12)
    s = re.sub(r"\s*\(/?<compiler-generated>(:\d+)?\)\s*$", "", s)
    s = re.sub(r"\s*\+\s*\d+\s*$", "", s)                 # + 40
    return s.strip() or image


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
    exception = asc_crashes.pub_exception(crash.exception)
    top = [_function(f) for f in crash.frames if f.own][:3]
    if crash.form == "jetsam":
        return f"{exception} | {asc_crashes.pub_image(crash.process or '?')} (no stack)"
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
    """A crash's mark in the issue's state: a hash of App Store Connect's submission id, which holds no time (a hash
    of the time would give the time of day back to anyone who tries the 86,400 seconds of the day). A report with no
    submission id (a folder's) is marked by its build, day, number and signature."""
    if r.sid:
        return hashlib.sha256(f"submission:{r.sid}".encode()).hexdigest()[:16]
    return hashlib.sha256(f"{r.build}@{_day(r.created)}#{r.number}:{signature(r.crash)}".encode()).hexdigest()[:16]


def _bnum(b: str) -> int:
    return int(b) if str(b).isdigit() else -1


# Edges: not a letter or digit on either side ('_' breaks a word here, where \b would not).
_L, _R = r"(?<![A-Za-z0-9])", r"(?![A-Za-z0-9])"
# Upper-case words of 10 to 12 letters that Apple's logs use; any other is read as a serial or a team id.
_KNOWN_WORDS = {"SPRINGBOARD", "FRONTBOARD", "RUNNINGBOARD", "CODESIGNING", "BACKBOARDD", "ASSERTIOND",
                "LIBSYSTEM", "WATCHKITAPP", "APPLE_WATCH"}
_SCRUBS = [
    # A UUID with dashes or underscores, or split across lines at a dash.
    (re.compile(_L + r"[0-9A-Fa-f]{8}[-_]\s*[0-9A-Fa-f]{4}[-_]\s*[0-9A-Fa-f]{4}[-_]\s*[0-9A-Fa-f]{4}[-_]\s*[0-9A-Fa-f]{12}" + _R), "<id>"),
    (re.compile(_L + r"[0-9A-Fa-f]{8}[-_][0-9A-Fa-f]{16}" + _R), "<id>"),
    # A team id or a serial: 10 to 12 letters and digits in one case, or upper-case groups joined by dashes.
    (re.compile(_L + r"(?=[A-Z0-9]*\d)(?=[A-Z0-9]*[A-Z])[A-Z0-9]{10,12}" + _R), "<id>"),
    (re.compile(_L + r"(?!0x)(?=[a-z0-9]*\d)(?=[a-z0-9]*[a-z])[a-z0-9]{10,12}" + _R), "<id>"),  # not an address
    (re.compile(_L + r"(?=[A-Z0-9-]*\d)(?=[A-Z0-9-]*[A-Z])[A-Z0-9]{2,6}(?:-[A-Z0-9]{2,6}){1,4}" + _R), "<id>"),
    # An opaque id: 12 or more hex digits, letters and digits mixed or not.
    (re.compile(_L + r"[0-9a-fA-F]{12,}" + _R), "<id>"),
    # An IPv6 address written short (fe80::1), with at least one digit.
    (re.compile(r"(?<![\w:])(?=[0-9a-fA-F:]*\d)(?:[0-9a-fA-F]{1,4}:){0,7}:(?::?[0-9a-fA-F]{1,4}){1,7}(?![\w:])"), "<ip>"),
    # A phone number: +country..., (555) 010-0199 or 555-010-0199.
    (re.compile(r"\+\d{1,3}[ .-]?\(?\d{1,4}\)?(?:[ .-]?\d{2,4}){2,4}" + _R), "<number>"),
    (re.compile(r"\(\d{3}\)\s?\d{3}[-.\s]\d{4}" + _R), "<number>"),
    (re.compile(_L + r"\d{3}[-.]\d{3}[-.]\d{4}" + _R), "<number>"),
    # A home folder's name.
    (re.compile(r"/(Users|home|var/mobile/Containers/Data/Application)/[^/\s]+"), r"/\1/<name>"),
]
_UPPER_WORD = re.compile(r"(?<![A-Za-z0-9_])[A-Z]{10,12}(?![A-Za-z0-9_])")  # EXC_BREAKPOINT is one word
# Times of day, a date keeping its day: 2026-12-19 09:41:27 +0000, 20261219T094127Z, 09:41, 9:41 AM, 09.41.27, and
# epoch seconds (2020 to 2033).
_DATE_TIME = re.compile(r"(\d{4}-\d{2}-\d{2})[ T]\d{1,2}:\d{2}(:\d{2})?(\.\d+)?\s*(Z|[+-]\d{2}:?\d{2})?")
_BASIC_DATE_TIME = re.compile(_L + r"(\d{4})(\d{2})(\d{2})T\d{4}(\d{2})?(\.\d+)?(Z|[+-]\d{4})?" + _R)
_TIME = re.compile(r"(?<![\d:.])\d{1,2}:\d{2}(:\d{2})?(\.\d+)?(\s?[AaPp]\.?[Mm]\.?" + _R + r")?(?![\d:])")
_DOT_TIME = re.compile(r"(?<![\d.])\d{1,2}\.\d{2}\.\d{2}(?![\d.])")
_EPOCH = re.compile(r"(?<![A-Za-z0-9.])(1[6-9]\d{8}|20\d{8})(\.\d+)?(?![\d.])")
_DIGITS = re.compile(r"(?<![A-Za-z0-9.])\d{12,}(?![\d.])")


def issue_scrub(text: str) -> str:
    """The reader's scrub, then anything shaped like a team id, a serial number, an opaque id, a short IPv6 address,
    a phone number or a home folder's name, and any time of day (a date keeps its day only): an issue is public for
    good, and so is the job's log."""
    text = asc_crashes.scrub(text)
    text = _DATE_TIME.sub(r"\1", text)
    text = _BASIC_DATE_TIME.sub(r"\1-\2-\3", text)
    for pattern_, blank in _SCRUBS:
        text = pattern_.sub(blank, text)
    text = _UPPER_WORD.sub(lambda m: m.group(0) if m.group(0) in _KNOWN_WORDS else "<id>", text)
    text = _EPOCH.sub("<time>", _DIGITS.sub("<id>", text))
    return _DOT_TIME.sub("<time>", _TIME.sub("<time>", text))


def _fence_safe(text: str) -> str:
    """Nothing that ends a code fence or opens an HTML comment (which would hide or forge the state markers)."""
    return text.replace("`", "'").replace("<!--", "<! --").replace("-->", "-- >")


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
    lines = [f"**Crash signature:** `{_fence_safe(g.title)}`", f"**Kind:** {g.tag}", ""]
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
        signal = asc_crashes.pub_signal(c.signal)
        lines += ["", f"### Crashed thread (newest crash, build {newest.build})", "", "```",
                  f"exception={asc_crashes.pub_exception(c.exception)}" + (f" signal={signal}" if signal else "")]
        lines += [_fence_safe(asc_crashes.frame_line(f)) for f in c.frames[:15]]
        if not c.frames:
            lines.append(f"  ({c.label})")
        lines += ["```", "", f"Symbols: {_fence_safe(newest.symbols_note or 'as in Apple log')}"]
    # The markers are ours (hashes, build numbers, versions, days), added after the scrub so the hashes stay whole.
    return issue_scrub("\n".join(lines)) + "\n\n" + "\n".join(
        [f"<!-- tfcrash-key: {g.key} -->", f"<!-- tfcrash-state: {json.dumps(state, sort_keys=True)} -->"])


def _last(mark: re.Pattern, body: str):
    """The last marker in the body: the bot writes its markers at the end, so an earlier one is someone else's."""
    found = list(mark.finditer(body or ""))
    return found[-1] if found else None


_DEVICE_SHAPE = re.compile(r"[A-Z_]{2,20}( [A-Za-z]{2,10} \d{1,3}(\.\d{1,3}){0,2})?")
_DAY_SHAPE = re.compile(r"\d{4}-\d{2}-\d{2}")


def _state_of(issue: dict) -> dict:
    """The issue's state, every entry checked for its shape; a wrong entry is dropped, never trusted."""
    m = _last(STATE_MARK, issue.get("body") or "")
    try:
        raw = json.loads(m.group(1)) if m else {}
    except ValueError:
        raw = {}
    raw = raw if isinstance(raw, dict) else {}
    state: dict = {"seen": [], "builds": {}, "versions": {}, "devices": []}
    if isinstance(raw.get("seen"), list):
        state["seen"] = [x for x in raw["seen"] if isinstance(x, str) and re.fullmatch(r"[0-9a-f]{16}", x)][-300:]
    if isinstance(raw.get("builds"), dict):
        state["builds"] = {b: n for b, n in raw["builds"].items()
                           if (b == "?" or re.fullmatch(BUILD_SHAPE, b)) and isinstance(n, int) and 0 < n < 10 ** 6}
    if isinstance(raw.get("versions"), dict):
        state["versions"] = {b: v for b, v in raw["versions"].items() if b in state["builds"]
                             and isinstance(v, str) and re.fullmatch(BUILD_SHAPE, v)}
    if isinstance(raw.get("devices"), list):
        state["devices"] = [d for d in raw["devices"] if isinstance(d, str) and _DEVICE_SHAPE.fullmatch(d)][:50]
    for key in ("first", "last"):
        if isinstance(raw.get(key), str) and _DAY_SHAPE.fullmatch(raw[key]):
            state[key] = raw[key]
    if raw.get("approximate") is True:
        state["approximate"] = True
    return state


def plan_issues(groups: list[Group], issues: list[dict], shipped: list[dict], now: datetime) -> list[dict]:
    """The writes to make, each {action, number?, title, body?, comment?, state?}; no write happens here."""
    by_key = {}
    for issue in issues:
        m = _last(KEY_MARK, issue.get("body") or "")
        author = ((issue.get("user") or {}).get("login") or "")
        if m and "pull_request" not in issue and author in BOT_LOGINS:
            by_key.setdefault(m.group(1), issue)
    actions, opens = [], 0
    for g in groups:
        issue = by_key.get(g.key)
        state = _state_of(issue) if issue else {"seen": [], "builds": {}, "versions": {}, "devices": []}
        new = [r for r in g.reports if _crash_id(r) not in state["seen"]]
        if issue and not new:
            continue
        if issue is None:
            opens += 1
            if opens > MAX_OPENS:
                actions.append({"action": "held", "key": g.key, "tag": g.tag, "new": len(new),
                                "title": issue_scrub(f"[{g.tag}] {g.title}")[:240]})
                continue
        for r in new:
            r.build = _build(r.build)  # checked again: the id above never depends on it
            state["seen"].append(_crash_id(r))
            state["builds"][r.build] = state["builds"].get(r.build, 0) + 1
            if r.crash and re.fullmatch(BUILD_SHAPE, r.crash.version or ""):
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
        title = _fence_safe(issue_scrub(f"[{g.tag}] {g.title}"))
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
    touched = {a.get("number") for a in actions if a.get("number") is not None}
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
    lines += held_lines(actions)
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


def held_lines(actions: list[dict]) -> list[str]:
    held = [a for a in actions if a["action"] == "held"]
    if not held:
        return []
    return [f"{P}ISSUE held back: {len(held)} new signature(s) over the cap of {MAX_OPENS} new issues a run; "
            "they open on a later run"] + [f"{P}ISSUE held {a['key']} ({a['new']} crash(es)): {a['title']}" for a in held]


def describe(actions: list[dict]) -> list[str]:
    out = held_lines(actions)
    for a in actions:
        if a["action"] == "held":
            continue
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
    app, reports, shipped, skipped = collect(asc_get, bundle_id, newest)
    if app is None:
        return 1, [f"{P}ERROR no app record for this bundle ID in this team"]
    unreadable = [f"{P}SKIPPED {skipped} crash log(s) in a shape no reader expects: not read, the others were"] \
        if skipped else []
    if not reports:
        lines = [f"{P}NONE no crash shared from TestFlight for this app"] + unreadable
        reports_groups: list[Group] = []
    else:
        lines = [f"{P}COUNT {len(reports)} newest shared crash(es)"] + unreadable
        cache: dict[str, tuple] = {}
        for r in reports:
            if r.build not in cache:
                cache[r.build] = dsyms_for(r.build)
            dsyms, why = cache[r.build]
            symbolicate(r, dsyms, tool, why)
            mark_unsymbolicated(r)
            lines.append(f"{P}{r.number} build={r.build} when={r.created} "
                         f"device={asc_crashes.pub_word(r.family, r'[A-Z_]{2,20}')} "
                         f"os={asc_crashes.pub_word(r.os, r'[0-9]{1,3}(\.[0-9]{1,3}){0,2}')}")
            body = asc_crashes.render(r.crash, frames) if r.crash else ["crash log not served or empty"]
            lines += [f"{P}{r.number} {l}" for l in body]
            lines.append(f"{P}{r.number} symbols: {r.symbols_note or '-'}")
            lines.append(f"{P}{r.number} comment: {'the tester added one (not printed)' if r.commented else 'none'}")
        reports_groups = group(reports)
        for g in reports_groups:
            per_build = ", ".join(f"{b}:{sum(1 for r in g.reports if r.build == b)}"
                                  for b in sorted({r.build for r in g.reports}, key=_bnum))
            lines.append(f"{P}SIG {g.key} [{g.tag}] count={len(g.reports)} builds={per_build} {g.title}")
    keys = [g.key for g in reports_groups]
    if mode == "off":
        return 0, log_scrub(lines, keys)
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
    return 0, log_scrub(lines, keys)


def log_scrub(lines: list[str], keys: list[str]) -> list[str]:
    """The job log is public too: the same scrub as an issue, sparing the signatures' own keys (hashes we made)."""
    out = []
    for line in lines:
        for i, key in enumerate(keys):
            line = line.replace(key, f"\x00{chr(0x41 + i % 26)}{i}\x00")
        line = issue_scrub(line)
        for i, key in enumerate(keys):
            line = line.replace(f"\x00{chr(0x41 + i % 26)}{i}\x00", key)
        out.append(line)
    return out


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
        try:
            crashes = asc_crashes.parse_all(text)
        except Exception:  # a report in a shape no parser expects: skipped and counted, the others still read
            skipped += 1
            continue
        for crash in crashes:
            if crash.form != "metrickit" and not asc_crashes._is_ours(crash.process):
                continue  # another app's report
            reports.append(Report(len(reports) + 1, _when(crash.when), _build(crash.build), "?",
                                  crash.os_line or "?", False, crash))
    if not reports:
        return 0, [f"{P}NONE no report of the app in the folder" + (f" ({skipped} unreadable)" if skipped else "")]
    lines = [f"{P}COUNT {len(reports)} report(s) of the app in the folder"
             + (f" ({skipped} unreadable, skipped)" if skipped else "")]
    for r in reports:
        symbolicate(r, dsyms, tool, why)
        mark_unsymbolicated(r)
        lines.append(f"{P}{r.number} build={r.build} when={r.created} form={r.crash.form}")
        lines += [f"{P}{r.number} {l}" for l in asc_crashes.render(r.crash, frames)]
        lines.append(f"{P}{r.number} symbols: {r.symbols_note or '-'}")
    groups = group(reports)
    for g in groups:
        per_build = ", ".join(f"{b}:{sum(1 for r in g.reports if r.build == b)}"
                              for b in sorted({r.build for r in g.reports}, key=_bnum))
        lines.append(f"{P}SIG {g.key} [{g.tag}] count={len(g.reports)} builds={per_build} {g.title}")
    return 0, log_scrub(lines, [g.key for g in groups])


# ---- GitHub -------------------------------------------------------------------------------------------------------

class GitHubError(Exception):
    def __init__(self, status: int):
        super().__init__(str(status))
        self.status = status


API_BASE = "https://api.github.com"


def github(repo: str, token: str):
    def call(method: str, path: str, body: dict | None):
        url = path if path.startswith("https://") else f"{API_BASE}/repos/{repo}{path}"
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
                    if not dest.is_relative_to(target.resolve()):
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
