#!/usr/bin/env python3
"""The crashes testers shared from TestFlight, read through the App Store Connect API and printed in the job log.

When a TestFlight build crashes, TestFlight offers to share the crash (or the person sends it from TestFlight > Amika >
Send Beta Feedback); a shared crash reaches App Store Connect, which serves it as a beta feedback crash submission with
a crash log (docs/TESTFLIGHT_CRASHES.md):

    GET /v1/apps/{id}/betaFeedbackCrashSubmissions   newest first (sort=-createdDate), the build included
    GET /v1/betaFeedbackCrashSubmissions/{id}/crashLog   its logText: an .ips report, or the older text form

    python3 .github/scripts/asc_crashes.py <bundle id> <key id> <issuer id> <.p8 path> [--newest N] [--frames N]
    python3 .github/scripts/asc_crashes.py --dir <folder of pulled reports> [--dsym <folder of dSYMs>]

Reads every form: .ips (and Jetsam memory reports), the older .crash text, MetricKit's JSON and KSCrash's JSON.

Per crash it prints the build number and the time, the device's model and OS version, the exception type and codes,
the termination reason, the crashed thread's frames (the app's own frames first) and the tester's comment. Every line
starts with TFCRASH- so the log is searched for it; no crash shared: TFCRASH-NONE.

The job log is public. The API's e-mail and tester fields are never asked for, and the crash log's identifying fields
(incident identifier, crash reporter key, device name, UDID, serial, IP, paths holding them) are never printed: the
lines are built from named fields only, the testers' names are blanked in a comment
(read for that alone), then any address, UUID, long hex string or IP left in them (a comment, a
reason) is blanked. The crash logs are never written to disk. Standard library and openssl only (asc_check.py's token).
"""
from __future__ import annotations

import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass, field
from pathlib import Path

import crash_reports

PREFIX = "TFCRASH-"

# What may identify the person or their devices, wherever it turns up in a printed line.
_SCRUB = [
    (re.compile(r"[\w.+-]+@[\w-]+(\.[\w-]+)+"), "<address>"),
    (re.compile(r"\b[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}\b"), "<id>"),
    (re.compile(r"\b[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}\b"), "<id>"),  # a newer device's UDID
    (re.compile(r"\b[0-9A-Fa-f]{32,}\b"), "<id>"),
    (re.compile(r"\b\d{1,3}(\.\d{1,3}){3}\b"), "<ip>"),
    (re.compile(r"\b[0-9a-fA-F]{0,4}(:[0-9a-fA-F]{0,4}){5,7}\b"), "<ip>"),
]
# In free text (the tester's comment) only: a phone number. Not on the other lines, where dates and codes look alike.
_PHONE = re.compile(r"\+?\d[\d ().-]{7,}\d")


def scrub(text: str, free_text: bool = False) -> str:
    for pattern, blank in _SCRUB:
        text = pattern.sub(blank, text)
    return _PHONE.sub("<number>", text) if free_text else text


def safe_model(model: str | None, family: str | None) -> str:
    """The hardware model (iPhone18,2) and family only; anything else in the field is not printed."""
    model = (model or "").strip()
    if re.fullmatch(r"[A-Za-z]+\d+,\d+", model):
        return f"{model} ({family or '?'})"
    return family or "?"


# ---- the crash log ----------------------------------------------------------------------------------------------

def _is_app_image(path: str, name: str, app: str) -> bool:
    if name and (name == app or name.startswith("Amika") or name.startswith("Mind")):
        return True
    return bool(path) and (".app/" in path) and not path.startswith(("/System/", "/usr/"))


@dataclass
class Frame:
    index: int
    image: str
    symbol: str            # as the log has it: a name (+ offset, file:line) or "0x<load> + <offset>"
    address: int | None    # the frame's address in the process, when the log gives it
    own: bool = False      # in one of the app's own images


@dataclass
class Image:
    name: str
    uuid: str              # lower-case hex, no dashes ("" when unknown); used to match a dSYM, never printed
    load: int | None
    own: bool


@dataclass
class Crash:
    exception: str = "?"
    codes: str = "?"
    signal: str = ""
    subtype: str = ""
    reasons: list[str] = field(default_factory=list)
    info: list[str] = field(default_factory=list)
    os_line: str = ""
    label: str = "no crashed thread named"
    frames: list[Frame] = field(default_factory=list)
    images: dict[str, Image] = field(default_factory=dict)
    form: str = "ips"
    process: str = ""      # the crashed process's name (to keep only the app's reports from a folder)
    build: str = ""        # the app's build number when the log gives it
    when: str = ""         # the crash's time when the log gives it
    version: str = ""      # the app's version (1.0) when the log gives it


def _uuid(value: str) -> str:
    return re.sub(r"[^0-9a-f]", "", (value or "").lower())


def _parse_ips(header: dict, body: dict) -> Crash:
    used = body.get("usedImages") or []
    app = header.get("app_name") or body.get("procName") or ""
    exception = body.get("exception") or {}
    termination = body.get("termination") or {}
    crash = Crash(form="ips", exception=str(exception.get("type", "?")), codes=str(exception.get("codes", "?")),
                  signal=str(exception.get("signal", "?")), subtype=str(exception.get("subtype") or ""))
    crash.os_line = str(header.get("os_version") or (body.get("osVersion") or {}).get("train") or "")
    crash.when = str(header.get("timestamp") or body.get("captureTime") or "")
    crash.version = str(header.get("app_version") or (body.get("bundleInfo") or {}).get("CFBundleShortVersionString") or "")
    crash.process, crash.build = str(app), str(header.get("build_version") or (body.get("bundleInfo") or {}).get("CFBundleVersion") or "")
    if termination:
        reasons = " | ".join(str(r) for r in termination.get("reasons") or [])
        crash.reasons.append(f"termination namespace={termination.get('namespace', '?')} code={termination.get('code', '?')} "
                             f"{termination.get('indicator', '')} {reasons}"[:400])
    info = body.get("asi")
    if isinstance(info, dict):
        for owner, words in info.items():
            for word in words if isinstance(words, list) else [words]:
                crash.info.append(f"info {owner}: {str(word)[:300]}")
    images: list[Image] = []
    for u in used:
        name = str(u.get("name") or "?")
        base = u.get("base")
        images.append(Image(name, _uuid(str(u.get("uuid") or "")), base if isinstance(base, int) else None,
                            _is_app_image(str(u.get("path", "")), name, app)))
    crash.images = {i.name: i for i in images if i.name != "?"}
    threads = body.get("threads") or []
    faulting = body.get("faultingThread")
    backtrace = body.get("lastExceptionBacktrace")
    if isinstance(backtrace, list) and backtrace:
        stack, crash.label = backtrace, "exception backtrace"
    elif isinstance(faulting, int) and 0 <= faulting < len(threads):
        stack, crash.label = threads[faulting].get("frames") or [], f"thread {faulting} crashed"
        if threads[faulting].get("queue"):
            crash.label += f" (queue {threads[faulting]['queue']})"
    else:
        stack = []
    for i, f in enumerate(stack):
        index = f.get("imageIndex")
        image = images[index] if isinstance(index, int) and 0 <= index < len(images) else Image("?", "", None, False)
        offset = f.get("imageOffset")
        address = image.load + offset if image.load is not None and isinstance(offset, int) else None
        symbol = f.get("symbol") or f"+{offset if offset is not None else '?'}"
        crash.frames.append(Frame(i, image.name, symbol, address, image.own))
    return crash


_FRAME = re.compile(r"^(\d+)\s+(\S+)\s+(0x[0-9a-fA-F]+)\s+(.*)$")
_IMAGE = re.compile(r"^\s*(0x[0-9a-fA-F]+)\s*-\s*(0x[0-9a-fA-F]+)\s+\+?(\S+)\s+\S+\s+<([0-9a-fA-F-]+)>\s*(.*)$")


def _parse_text(text: str) -> Crash:
    """The older text form: 'Exception Type:' lines, 'Thread N Crashed:' and its frames, 'Binary Images:'."""
    fields: dict[str, str] = {}
    for line in text.splitlines():
        key, sep, value = line.partition(":")
        if sep and key.strip() in ("Process", "Exception Type", "Exception Codes", "Exception Subtype",
                                   "Termination Reason", "Termination Description", "Triggered by Thread",
                                   "Crashed Thread", "Exception Reason", "OS Version", "Version", "Date/Time"):
            fields.setdefault(key.strip(), value.strip())
    app = fields.get("Process", "").split("[")[0].strip()
    crash = Crash(form="text", exception=fields.get("Exception Type", "?"), codes=fields.get("Exception Codes", "?"),
                  subtype=fields.get("Exception Subtype", ""), os_line=fields.get("OS Version", ""), process=app,
                  build=(re.findall(r"\(([^()]+)\)", fields.get("Version", "")) or [""])[-1],
                  when=fields.get("Date/Time", ""), version=fields.get("Version", "").split("(")[0].strip())
    for key in ("Termination Reason", "Termination Description", "Exception Reason"):
        if fields.get(key):
            crash.reasons.append(f"{key.lower()}: {fields[key][:400]}")
    lines_all = text.splitlines()
    start = next((i for i, l in enumerate(lines_all) if l.startswith("Binary Images:")), None)
    if start is not None:
        for line in lines_all[start + 1:]:
            match = _IMAGE.match(line)
            if not match:
                continue
            name = match.group(3)
            crash.images.setdefault(name, Image(name, _uuid(match.group(4)), int(match.group(1), 16),
                                                _is_app_image(match.group(5), name, app)))
    crashed = next((i for i, l in enumerate(lines_all) if re.match(r"^(Thread \d+ Crashed|Last Exception Backtrace)", l)), None)
    if crashed is not None:
        crash.label = lines_all[crashed].rstrip(":")
        for line in lines_all[crashed + 1:]:
            match = _FRAME.match(line.strip())
            if not match:
                break
            name = match.group(2)
            image = crash.images.get(name)
            own = image.own if image else _is_app_image("", name, app)
            crash.frames.append(Frame(int(match.group(1)), name, match.group(4), int(match.group(3), 16), own))
    return crash


# ---- other formats: a Jetsam (memory) report, MetricKit's JSON, KSCrash's JSON ------------------------------------

MACH_EXCEPTIONS = {1: "EXC_BAD_ACCESS", 2: "EXC_BAD_INSTRUCTION", 3: "EXC_ARITHMETIC", 4: "EXC_EMULATION",
                   5: "EXC_SOFTWARE", 6: "EXC_BREAKPOINT", 7: "EXC_SYSCALL", 8: "EXC_MACH_SYSCALL",
                   9: "EXC_RPC_ALERT", 10: "EXC_CRASH", 11: "EXC_RESOURCE", 12: "EXC_GUARD", 13: "EXC_CORPSE_NOTIFY"}
SIGNALS = {4: "SIGILL", 5: "SIGTRAP", 6: "SIGABRT", 8: "SIGFPE", 9: "SIGKILL", 10: "SIGBUS", 11: "SIGSEGV", 15: "SIGTERM"}
APP_PREFIXES = ("Amika", "Mind")


def _is_ours(name: str) -> bool:
    return bool(name) and os.path.basename(name).startswith(APP_PREFIXES)


def _parse_jetsam(header: dict, body: dict) -> Crash | None:
    """A JetsamEvent report: iOS ended apps for memory. It has no stack. Only the app's own entry is read (the other
    processes listed are other apps the person runs, never printed); None when the app was not ended by it."""
    processes = body.get("processes") or []
    ours = [p for p in processes if isinstance(p, dict) and _is_ours(str(p.get("name", "")))]
    killed = [p for p in ours if p.get("reason") or p.get("killDelta") is not None]
    if not killed:
        return None
    p = killed[0]
    largest = str(body.get("largestProcess", ""))
    crash = Crash(form="jetsam", exception="JetsamEvent", codes="-", signal="SIGKILL",
                  process=str(p.get("name", "")), label="memory kill (a Jetsam report has no stack)")
    crash.os_line = str(header.get("os_version") or "")
    pages = p.get("rpages")
    crash.reasons.append(f"jetsam reason={p.get('reason', '?')}"
                         + (f" resident={int(pages) * 16384 // (1024 * 1024)} MB" if isinstance(pages, int) else "")
                         + f" largest process: {'this app' if _is_ours(largest) else 'another process'}")
    return crash


def _metric_frames(roots: list) -> list[dict]:
    """A MetricKit call stack: each frame's subFrames hold its caller; the first root is the top of the stack."""
    out, frame = [], (roots[0] if roots else None)
    while isinstance(frame, dict) and len(out) < 512:
        out.append(frame)
        subs = frame.get("subFrames") or []
        frame = subs[0] if subs else None
    return out


def _parse_metric_one(d: dict) -> Crash:
    meta = d.get("diagnosticMetaData") or {}
    etype, sig = meta.get("exceptionType"), meta.get("signal")
    crash = Crash(form="metrickit", exception=MACH_EXCEPTIONS.get(etype, f"exception {etype}") if etype is not None else "?",
                  codes=str(meta.get("exceptionCode", "?")), signal=SIGNALS.get(sig, str(sig) if sig is not None else ""),
                  build=str(meta.get("appBuildVersion") or ""), os_line=str(meta.get("osVersion") or ""),
                  version=str(meta.get("appVersion") or ""))
    if meta.get("terminationReason"):
        crash.reasons.append(f"termination reason: {str(meta['terminationReason'])[:400]}")
    reason = meta.get("exceptionReason")
    if isinstance(reason, dict):
        crash.reasons.append(f"exception reason: {reason.get('exceptionName') or reason.get('className') or '?'}: "
                             f"{str(reason.get('composedMessage') or '')[:300]}")
    stacks = (d.get("callStackTree") or {}).get("callStacks") or []
    stack = next((s for s in stacks if s.get("threadAttributed")), stacks[0] if stacks else {})
    crash.label = "thread attributed to the crash (MetricKit)"
    for i, f in enumerate(_metric_frames(stack.get("callStackRootFrames") or [])):
        name = str(f.get("binaryName") or "?")
        address, offset = f.get("address"), f.get("offsetIntoBinaryTextSegment")
        load = address - offset if isinstance(address, int) and isinstance(offset, int) else None
        own = _is_ours(name)
        crash.images.setdefault(name, Image(name, _uuid(str(f.get("binaryUUID") or "")), load, own))
        crash.frames.append(Frame(i, name, f"0x{load:x} + {offset}" if load is not None else f"+{offset}",
                                  address if isinstance(address, int) else None, own))
    crash.process = next((f.image for f in crash.frames if f.own), "")
    return crash


def _parse_metrickit(data: dict) -> list[Crash]:
    diags = data.get("crashDiagnostics")
    if isinstance(diags, list):
        return [_parse_metric_one(d) for d in diags if isinstance(d, dict)]
    return [_parse_metric_one(data)]


def _parse_kscrash(data: dict) -> Crash:
    system = data.get("system") or {}
    report = data.get("crash") or {}
    error = report.get("error") or {}
    mach, signal = error.get("mach") or {}, error.get("signal") or {}
    exception = mach.get("exception_name") or MACH_EXCEPTIONS.get(mach.get("exception"), "") or \
        {"nsexception": "NSException", "cpp_exception": "C++ exception"}.get(error.get("type"), error.get("type") or "?")
    crash = Crash(form="kscrash", exception=str(exception), codes=str(mach.get("code", "?")),
                  signal=str(signal.get("name") or SIGNALS.get(signal.get("signal"), "")),
                  build=str(system.get("CFBundleVersion") or ""), os_line=f"{system.get('system_name', '')} "
                                                                       f"{system.get('system_version', '')}".strip(),
                  process=str(system.get("CFBundleExecutable") or system.get("process_name") or ""),
                  when=str((data.get("report") or {}).get("timestamp") or ""),
                  version=str(system.get("CFBundleShortVersionString") or ""))
    ns = error.get("nsexception") or {}
    if ns:
        crash.reasons.append(f"exception reason: {ns.get('name', '?')}: {str(ns.get('reason') or error.get('reason') or '')[:300]}")
    elif error.get("cpp_exception"):
        crash.reasons.append(f"exception reason: C++ {(error['cpp_exception'] or {}).get('name', '?')}: {str(error.get('reason') or '')[:300]}")
    elif error.get("reason"):
        crash.reasons.append(f"reason: {str(error['reason'])[:300]}")
    for b in data.get("binary_images") or []:
        name = os.path.basename(str(b.get("name") or "?"))
        crash.images.setdefault(name, Image(name, _uuid(str(b.get("uuid") or "")), b.get("image_addr"),
                                            _is_app_image(str(b.get("name") or ""), name, crash.process)))
    threads = report.get("threads") or []
    crashed = next((t for t in threads if t.get("crashed")), None)
    if crashed is not None:
        crash.label = f"thread {crashed.get('index', '?')} crashed"
        for i, f in enumerate((crashed.get("backtrace") or {}).get("contents") or []):
            name = os.path.basename(str(f.get("object_name") or "?"))
            image = crash.images.get(name)
            addr = f.get("instruction_addr")
            symbol = f.get("symbol_name")
            if symbol and isinstance(addr, int) and isinstance(f.get("symbol_addr"), int):
                symbol = f"{symbol} + {addr - f['symbol_addr']}"
            elif not symbol and image and image.load is not None and isinstance(addr, int):
                symbol = f"0x{image.load:x} + {addr - image.load}"
            crash.frames.append(Frame(i, name, symbol or "?", addr if isinstance(addr, int) else None,
                                      image.own if image else _is_ours(name)))
    return crash


def parse_all(log_text: str) -> list[Crash]:
    """Every crash in a file: an .ips report (or a Jetsam one), the older text form, MetricKit's JSON (one diagnostic
    or a payload with crashDiagnostics) or KSCrash's JSON. [] when it holds none of the app's."""
    if not log_text or not log_text.strip():
        return []
    try:
        whole = json.loads(log_text)
    except ValueError:
        whole = None
    if isinstance(whole, dict):
        if "crashDiagnostics" in whole or "callStackTree" in whole:
            return _parse_metrickit(whole)
        if "crash" in whole and ("binary_images" in whole or "system" in whole):
            return [_parse_kscrash(whole)]
    header, body = crash_reports.parse_ips(log_text)
    if body:
        if str(header.get("bug_type")) == "298" or "largestProcess" in body:
            jetsam = _parse_jetsam(header, body)
            return [jetsam] if jetsam else []
        return [_parse_ips(header, body)]
    crash = _parse_text(log_text)
    return [crash] if crash.frames or crash.exception != "?" else []


def parse_crash(log_text: str) -> Crash | None:
    """The crash log as data (the first crash in it), or None when it holds none."""
    found = parse_all(log_text)
    return found[0] if found else None


def render(crash: Crash, frames: int = 25) -> list[str]:
    """The lines to print for one crash, scrubbed; never the log's identifying fields."""
    lines = []
    if crash.os_line and crash.form != "text":
        lines.append(f"log os={crash.os_line}")
    lines.append(f"exception={crash.exception}" + (f" signal={crash.signal}" if crash.signal else "")
                 + f" codes={crash.codes}" + (f" subtype={crash.subtype}" if crash.subtype else ""))
    lines += crash.reasons + crash.info
    own = [f for f in crash.frames if f.own]
    lines.append(f"app frames ({crash.label}):" if own else f"app frames ({crash.label}): none")
    lines += [f"  {f.index} {f.image} {f.symbol}" for f in own[:frames]]
    lines.append(f"{crash.label}:")
    lines += [f"  {f.index} {f.image} {f.symbol}" for f in crash.frames[:frames]]
    return [scrub(line) for line in lines]


def crash_lines(log_text: str, frames: int = 25) -> list[str]:
    crash = parse_crash(log_text)
    if crash is None:
        return ["crash log empty (App Store Connect may still be symbolicating it)"]
    return render(crash, frames)


# ---- the API ------------------------------------------------------------------------------------------------------

class ApiError(Exception):
    def __init__(self, status: int, codes: list[str]):
        super().__init__(f"{status} {','.join(codes)}")
        self.status, self.codes = status, codes


SUBMISSION_FIELDS = "createdDate,comment,deviceModel,deviceFamily,osVersion,appPlatform,build,crashLog"


def run(bundle_id: str, get, newest: int = 10, frames: int = 25) -> tuple[int, list[str]]:
    """(exit code, lines). get(path) returns the API's JSON or raises ApiError."""
    q = urllib.parse.quote
    apps = get(f"/v1/apps?filter[bundleId]={q(bundle_id)}&fields[apps]=bundleId").get("data", [])
    app = next((a for a in apps if a.get("attributes", {}).get("bundleId") == bundle_id), None)
    if app is None:
        return 1, [f"{PREFIX}ERROR no app record for this bundle ID in this team"]
    page = get(f"/v1/apps/{q(app['id'])}/betaFeedbackCrashSubmissions?sort=-createdDate&limit={int(newest)}"
               f"&fields[betaFeedbackCrashSubmissions]={SUBMISSION_FIELDS}&include=build,tester&fields[builds]=version"
               "&fields[betaTesters]=firstName,lastName")
    submissions = page.get("data", [])[:newest]
    if not submissions:
        return 0, [f"{PREFIX}NONE no crash shared from TestFlight for this app"]
    builds = {b.get("id"): (b.get("attributes") or {}).get("version") for b in page.get("included", [])
              if b.get("type") == "builds"}
    # The testers' names, read only to blank them in a comment; never printed.
    names = {(n or "").strip() for t in page.get("included", []) if t.get("type") == "betaTesters"
             for n in ((t.get("attributes") or {}).get("firstName"), (t.get("attributes") or {}).get("lastName"))}
    names = sorted((n for n in names if len(n) > 1), key=len, reverse=True)
    lines = [f"{PREFIX}COUNT {len(submissions)} newest shared crash(es)"]
    for number, sub in enumerate(submissions, 1):
        a = sub.get("attributes") or {}
        build_ref = ((sub.get("relationships") or {}).get("build") or {}).get("data") or {}
        build = builds.get(build_ref.get("id"), "?")
        lines.append(scrub(f"{PREFIX}{number} build={build} when={a.get('createdDate', '?')} "
                           f"device={safe_model(a.get('deviceModel'), a.get('deviceFamily'))} "
                           f"os={a.get('osVersion', '?')} platform={a.get('appPlatform', '?')}"))
        try:
            log = get(f"/v1/betaFeedbackCrashSubmissions/{q(sub['id'])}/crashLog?fields[betaCrashLogs]=logText")
            text = ((log.get("data") or {}).get("attributes") or {}).get("logText") or ""
            body = crash_lines(text, frames)
        except ApiError as error:
            body = [f"crash log not served: {error.status} {' '.join(error.codes)}".rstrip()]
        lines += [f"{PREFIX}{number} {line}" for line in body]
        comment = scrub(" ".join((a.get("comment") or "").split()), free_text=True)
        for name in names:
            comment = re.sub(rf"(?i)\b{re.escape(name)}\b", "<name>", comment)
        lines.append(f"{PREFIX}{number} comment: {scrub(comment, free_text=True)[:500]}" if comment else f"{PREFIX}{number} comment: none")
    return 0, lines


def http_get(path: str, bearer: str) -> dict:
    import asc_check
    request = urllib.request.Request(asc_check.API + path, headers={"Authorization": f"Bearer {bearer}"})
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            raw = response.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as error:
        codes: list[str] = []
        try:
            codes = [str(e.get("code", "")) for e in json.loads(error.read() or b"{}").get("errors", [])]
        except (ValueError, AttributeError):
            pass
        raise ApiError(error.code, codes) from None


def main(argv: list[str]) -> int:
    if "--dir" in argv:
        # A folder of reports pulled from the iPhone (docs/TESTFLIGHT_CRASHES.md): symbolicated and grouped as
        # crash-watch does, with the dSYMs in --dsym (an Xcode archive's dSYMs folder, say); nothing is sent anywhere.
        import crash_symbols
        import crash_watch
        folder = argv[argv.index("--dir") + 1]
        dsym = argv[argv.index("--dsym") + 1] if "--dsym" in argv else ""
        frames = int(argv[argv.index("--frames") + 1]) if "--frames" in argv else 25
        code, lines = crash_watch.run_dir(Path(folder), Path(dsym) if dsym else None, crash_symbols.symbolizer(), frames)
        print("\n".join(lines))
        return code
    args, newest, frames = [], 10, 25
    it = iter(argv)
    for a in it:
        if a == "--newest":
            newest = int(next(it))
        elif a == "--frames":
            frames = int(next(it))
        else:
            args.append(a)
    if len(args) != 4:
        print("usage: asc_crashes.py <bundle id> <key id> <issuer id> <.p8 path> [--newest N] [--frames N]\n"
              "       asc_crashes.py --dir <folder of .ips/.crash/.json reports> [--dsym <folder>] [--frames N]")
        return 2
    import asc_check
    bundle_id, key_id, issuer, key_path = args
    bearer = asc_check.token(key_path, key_id, issuer)
    try:
        code, lines = run(bundle_id, lambda p: http_get(p, bearer), newest, frames)
    except ApiError as error:
        print(f"{PREFIX}ERROR App Store Connect refused a request: {error.status} {' '.join(error.codes)}".rstrip())
        return 1
    print("\n".join(lines))
    return code


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
