"""The UI tests (iPhone or Watch) a compile request asks compile.yml to run once both apps have built: a probe.

A UI-test failure in a deciding run used to cost another deciding run (about 100 minutes) to read more evidence; a
probe runs the named tests alone after compile.yml's build (lead run 47514814572: one Dynamic Type audit and one
Pairing test). Only the request file's last non-empty line counts, so an older request never runs again. It asks for a
probe by ending in "probe:" and one to six names, each AmikaPhoneUITests/Class or AmikaPhoneUITests/Class/testMethod,
or the same in AmikaPhoneTests, the unit tests hosted in the app (round 20: GivenNamesShipTests), or in
AmikaWatchUITests, the Watch app's UI tests (watch-alive: WristTapUITests was compiled and never run):

    - lead 1234abcd: why this compile ... probe: AmikaPhoneUITests/PairingUITests/testSettingsPairBridgeOpensTheScanner

Prints one -only-testing: argument per line for the iPhone's names, or with --watch first for the Watch's (they run on
their own simulator, in a step of their own), and nothing when the last line asks for none. The names go into an
xcodebuild command line, so a probe line with anything else in it is refused (exit 2) and nothing runs.

xcodebuild runs nothing for an -only-testing name that matches no test, and says nothing about it: probe 47637934285
named AmikaPhoneUITests/LabUITests/testLabPassesTheAccessibilityAudit (the file's name; its class is PhoneLabUITests),
and that test never started while the step looked like a run. So each name must be a class declared in
AmikaPhoneUITests (and its method one declared there) before anything runs, and after the run

    compile_probe.py --started docs/compile/REQUEST.md build/probe.log build/probe-watch.log

fails with words ("named but never started: ...") when a named test has no "Test Case ... started" line.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "AmikaPhoneUITests"
CLASS = re.compile(r"^\s*(?:final\s+)?class\s+([A-Za-z0-9_]+)\s*:\s*XCTestCase\b", re.M)
EXTENSION = re.compile(r"^\s*extension\s+([A-Za-z0-9_]+)\b", re.M)
METHOD = re.compile(r"\bfunc\s+(test[A-Za-z0-9_]*)\s*\(")
STARTED = re.compile(r"Test Case '-\[(AmikaPhone(?:UI)?Tests|AmikaWatchUITests)\.([A-Za-z0-9_]+) (test[A-Za-z0-9_]*)\]' started")

NAME = re.compile(r"(?:AmikaPhone(?:UI)?Tests|AmikaWatchUITests)/[A-Z][A-Za-z0-9]*(/test[A-Za-z0-9_]*)?")
WATCH = "AmikaWatchUITests/"
MARK = "probe:"
MOST = 6


class Refused(ValueError):
    """A probe line that names something other than the iPhone app's UI or unit tests or the Watch app's UI tests."""


def probe_names(text: str) -> list[str]:
    lines = [line for line in text.splitlines() if line.strip()]
    if not lines or MARK not in lines[-1]:
        return []
    names = lines[-1].rsplit(MARK, 1)[1].split()
    if not names:
        raise Refused("'probe:' names no test")
    if len(names) > MOST:
        raise Refused(f"a probe runs at most {MOST} names, this one has {len(names)}")
    for name in names:
        if not NAME.fullmatch(name):
            raise Refused(f"not a test name: {name!r} (AmikaPhoneUITests/Class[/testMethod], AmikaPhoneTests/... or AmikaWatchUITests/...)")
    if len({name.startswith(WATCH) for name in names}) > 1:
        raise Refused("one probe runs on one simulator: iPhone and Watch tests go in two requests (the job has 60 minutes)")
    return names


def declared(source: Path) -> dict[str, set[str]]:
    """Every XCTestCase class in the UI-test folder, with the test methods of the files that declare or extend it."""
    tests: dict[str, set[str]] = {}
    for path in sorted(source.glob("*.swift")):
        text = path.read_text(encoding="utf-8")
        methods = set(METHOD.findall(text))
        for name in CLASS.findall(text):
            tests.setdefault(name, set()).update(methods)
        for name in EXTENSION.findall(text):
            if name in tests or CLASS.search(text) is None:
                tests.setdefault(name, set()).update(methods)
    return {name: methods for name, methods in tests.items() if name.endswith("Tests")}


def unknown(names: list[str], source: Path) -> list[str]:
    """Why each name that matches no declared test would run nothing (empty when every name is there). `source` is the
    iPhone UI tests' folder; another target's name is looked up in that target's folder beside it."""
    problems = []
    for name in names:
        parts = name.split("/")
        folder = source if parts[0] == "AmikaPhoneUITests" else source.parent / parts[0]
        tests = declared(folder)
        cls = parts[1]
        if cls not in tests:
            hint = ""
            file = folder / f"{cls}.swift"
            if file.exists():
                inside = CLASS.findall(file.read_text(encoding="utf-8"))
                if inside:
                    hint = f" ({file.name} declares {', '.join(inside)})"
            problems.append(f"{name}: no XCTestCase class {cls} in {folder.name}{hint}")
        elif len(parts) == 3 and parts[2] not in tests[cls]:
            problems.append(f"{name}: {cls} declares no {parts[2]}")
    return problems


def never_started(names: list[str], log: str) -> list[str]:
    """The names with no "Test Case ... started" line in the probe's log (a class: none of its tests started)."""
    started = set(STARTED.findall(log))
    classes = {(module, cls) for module, cls, _ in started}
    missing = []
    for name in names:
        parts = name.split("/")
        ran = tuple(parts) in started if len(parts) == 3 else (parts[0], parts[1]) in classes
        if not ran:
            missing.append(name)
    return missing


def main(argv: list[str]) -> int:
    started_mode = len(argv) > 1 and argv[1] == "--started"
    watch = len(argv) > 1 and argv[1] == "--watch"
    request = argv[2] if started_mode or watch else argv[1]
    try:
        names = probe_names(Path(request).read_text(encoding="utf-8"))
        if not started_mode:
            problems = unknown(names, SOURCE)
            if problems:
                raise Refused("names that would run nothing: " + "; ".join(problems))
    except Refused as refused:
        print(f"probe refused: {refused}", file=sys.stderr)
        return 2
    if started_mode:
        if not names:
            print("no probe asked")
            return 0
        logs = [Path(path) for path in argv[3:]]
        log = "\n".join(path.read_text(encoding="utf-8", errors="replace") for path in logs if path.exists())
        missing = never_started(names, log)
        if missing:
            print(f"probe: named but never started: {', '.join(missing)}")
            return 1
        print(f"probe: every named test started ({len(names)} name(s))")
        return 0
    for name in names:
        if name.startswith(WATCH) == watch:
            print(f"-only-testing:{name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
