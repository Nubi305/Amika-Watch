"""The iPhone UI tests a compile request asks compile.yml to run once both apps have built: a probe.

A UI-test failure in a deciding run used to cost another deciding run (about 100 minutes) to read more evidence; a
probe runs the named tests alone after compile.yml's build (lead run 47514814572: one Dynamic Type audit and one
Pairing test). Only the request file's last non-empty line counts, so an older request never runs again. It asks for a
probe by ending in "probe:" and one to MOST names, each AmikaPhoneUITests/Class or AmikaPhoneUITests/Class/testMethod,
or the same in AmikaPhoneTests, the unit tests hosted in the app (round 20: GivenNamesShipTests), or
AmikaWatchUITests/Class[/testMethod], the Watch's UI tests, which compile.yml runs on the Ultra and the smallest Watch
(ci-green, lead run 50629755956: StreamingUITests failed on the Ultra, and only a deciding run could run it):

    - lead 1234abcd: why this compile ... probe: AmikaPhoneUITests/PairingUITests/testSettingsPairBridgeOpensTheScanner

Prints one -only-testing: argument per line for the iPhone names (with --watch, for the Watch names), or nothing when
the last line asks for none of them. The names go into an
xcodebuild command line, so a probe line with anything else in it is refused (exit 2) and nothing runs.

xcodebuild runs nothing for an -only-testing name that matches no test, and says nothing about it: probe 47637934285
named AmikaPhoneUITests/LabUITests/testLabPassesTheAccessibilityAudit (the file's name; its class is PhoneLabUITests),
and that test never started while the step looked like a run. So each name must be a class declared in
AmikaPhoneUITests (and its method one declared there) before anything runs, and after the run

    compile_probe.py --started docs/compile/REQUEST.md build/probe.log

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
MARK = "probe:"
# A slip guard, not the time limit: compile.yml stops the iPhone's tests at 31 minutes (the Watch's at 16) and --started
# then fails for each named test that never began. It was 6 while one branch asked at a time; one run for a joined batch
# names single tests of about a minute each (run 51024203473: 25 of its 26 tests took 14 minutes, the other waited out 11).
MOST = 16


class Refused(ValueError):
    """A probe line that names something other than the iPhone app's UI or unit tests or the Watch's UI tests."""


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
            raise Refused(f"not a test name: {name!r} (AmikaPhoneUITests/Class[/testMethod], AmikaPhoneTests/... or "
                          "AmikaWatchUITests/...)")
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
    UI tests' folder; an AmikaPhoneTests or AmikaWatchUITests name is looked up in that folder beside it."""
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


def for_watch(name: str) -> bool:
    return name.startswith("AmikaWatchUITests/")


def main(argv: list[str]) -> int:
    watch = "--watch" in argv
    argv = [arg for arg in argv if arg != "--watch"]
    started_mode = len(argv) > 1 and argv[1] == "--started"
    request = argv[2] if started_mode else argv[1]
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
        log_path = Path(argv[3])
        log = log_path.read_text(encoding="utf-8", errors="replace") if log_path.exists() else ""
        missing = never_started(names, log)
        if missing:
            print(f"probe: named but never started: {', '.join(missing)}")
            return 1
        print(f"probe: every named test started ({len(names)} name(s))")
        return 0
    for name in names:
        if for_watch(name) == watch:
            print(f"-only-testing:{name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
