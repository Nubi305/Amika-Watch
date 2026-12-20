#!/usr/bin/env python3
"""The crashes testers shared from TestFlight, read through the App Store Connect API and printed in the job log.

When a TestFlight build crashes, TestFlight offers to share the crash (or the person sends it from TestFlight > Amika >
Send Beta Feedback); a shared crash reaches App Store Connect, which serves it as a beta feedback crash submission with
a crash log (docs/TESTFLIGHT_CRASHES.md):

    GET /v1/apps/{id}/betaFeedbackCrashSubmissions   newest first (sort=-createdDate), the build included
    GET /v1/betaFeedbackCrashSubmissions/{id}/crashLog   its logText: an .ips report, or the older text form

    python3 .github/scripts/asc_crashes.py <bundle id> <key id> <issuer id> <.p8 path> [--newest N] [--frames N]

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
import re
import sys
import urllib.error
import urllib.parse
import urllib.request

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


def _ips_lines(header: dict, body: dict, frames: int) -> list[str]:
    images = body.get("usedImages") or []
    app = header.get("app_name") or body.get("procName") or ""
    exception = body.get("exception") or {}
    termination = body.get("termination") or {}
    lines = [f"exception={exception.get('type', '?')} signal={exception.get('signal', '?')} "
             f"codes={exception.get('codes', '?')}" + (f" subtype={exception['subtype']}" if exception.get("subtype") else "")]
    if termination:
        reasons = " | ".join(str(r) for r in termination.get("reasons") or [])
        lines.append(f"termination namespace={termination.get('namespace', '?')} code={termination.get('code', '?')} "
                     f"{termination.get('indicator', '')} {reasons}"[:400])
    info = body.get("asi")
    if isinstance(info, dict):
        for owner, words in info.items():
            for word in words if isinstance(words, list) else [words]:
                lines.append(f"info {owner}: {str(word)[:300]}")
    threads = body.get("threads") or []
    faulting = body.get("faultingThread")
    backtrace = body.get("lastExceptionBacktrace")
    if isinstance(backtrace, list) and backtrace:
        stack, label = backtrace, "exception backtrace"
    elif isinstance(faulting, int) and 0 <= faulting < len(threads):
        stack, label = threads[faulting].get("frames") or [], f"thread {faulting} crashed"
        if threads[faulting].get("queue"):
            label += f" (queue {threads[faulting]['queue']})"
    else:
        stack, label = [], "no crashed thread named"
    numbered = [(i, f) for i, f in enumerate(stack)]

    def is_app(frame: dict) -> bool:
        index = frame.get("imageIndex")
        image = images[index] if isinstance(index, int) and 0 <= index < len(images) else {}
        return _is_app_image(str(image.get("path", "")), str(image.get("name", "")), app)

    own = [(i, f) for i, f in numbered if is_app(f)]
    lines.append(f"app frames ({label}):" if own else f"app frames ({label}): none")
    lines += [f"  {i} {crash_reports.frame_line(f, images)}" for i, f in own[:frames]]
    lines.append(f"{label}:")
    lines += [f"  {i} {crash_reports.frame_line(f, images)}" for i, f in numbered[:frames]]
    return lines


_FRAME = re.compile(r"^(\d+)\s+(\S+)\s+0x[0-9a-fA-F]+\s+(.*)$")


def _text_lines(text: str, frames: int) -> list[str]:
    """The older text form: 'Exception Type:' lines, 'Thread N Crashed:' and its frames, 'Binary Images:'."""
    fields: dict[str, str] = {}
    for line in text.splitlines():
        key, sep, value = line.partition(":")
        if sep and key.strip() in ("Process", "Exception Type", "Exception Codes", "Exception Subtype",
                                   "Termination Reason", "Termination Description", "Triggered by Thread",
                                   "Crashed Thread", "Exception Reason", "Application Specific Information"):
            fields.setdefault(key.strip(), value.strip())
    app = fields.get("Process", "").split("[")[0].strip()
    app_images = {app} if app else set()
    lines_all = text.splitlines()
    if "Binary Images:" in text:
        for line in lines_all[lines_all.index(next(l for l in lines_all if l.startswith("Binary Images:"))) + 1:]:
            parts = line.split()
            path = parts[-1] if parts else ""
            name = parts[3].lstrip("+") if len(parts) > 3 else ""
            if name and _is_app_image(path, name, app):
                app_images.add(name)
    lines = [f"exception={fields.get('Exception Type', '?')} codes={fields.get('Exception Codes', '?')}"
             + (f" subtype={fields['Exception Subtype']}" if fields.get("Exception Subtype") else "")]
    for key in ("Termination Reason", "Termination Description", "Exception Reason"):
        if fields.get(key):
            lines.append(f"{key.lower()}: {fields[key][:400]}")
    stack: list[tuple[int, str, str]] = []
    crashed = next((i for i, l in enumerate(lines_all) if re.match(r"^(Thread \d+ Crashed|Last Exception Backtrace)", l)), None)
    label = lines_all[crashed].rstrip(":") if crashed is not None else "no crashed thread named"
    if crashed is not None:
        for line in lines_all[crashed + 1:]:
            match = _FRAME.match(line.strip())
            if not match:
                break
            stack.append((int(match.group(1)), match.group(2), match.group(3)))
    own = [s for s in stack if s[1] in app_images or _is_app_image("", s[1], app)]
    lines.append(f"app frames ({label}):" if own else f"app frames ({label}): none")
    lines += [f"  {i} {image} {symbol}" for i, image, symbol in own[:frames]]
    lines.append(f"{label}:")
    lines += [f"  {i} {image} {symbol}" for i, image, symbol in stack[:frames]]
    return lines


def crash_lines(log_text: str, frames: int = 25) -> list[str]:
    """The lines to print for one crash log, scrubbed; never the log's identifying fields."""
    if not log_text or not log_text.strip():
        return ["crash log empty (App Store Connect may still be symbolicating it)"]
    header, body = crash_reports.parse_ips(log_text)
    if body:
        lines = _ips_lines(header, body, frames)
        os_version = (header.get("os_version") or (body.get("osVersion") or {}).get("train") or "")
        if os_version:
            lines.insert(0, f"log os={os_version}")
    else:
        lines = _text_lines(log_text, frames)
    return [scrub(line) for line in lines]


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
        print("usage: asc_crashes.py <bundle id> <key id> <issuer id> <.p8 path> [--newest N] [--frames N]")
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
