"""The iPhone UI tests a compile request asks compile.yml to run once both apps have built: a probe.

A UI-test failure in a deciding run used to cost another deciding run (about 100 minutes) to read more evidence; a
probe runs the named tests alone after compile.yml's build (lead run 47514814572: one Dynamic Type audit and one
Pairing test). Only the request file's last non-empty line counts, so an older request never runs again. It asks for a
probe by ending in "probe:" and one to six names, each AmikaPhoneUITests/Class or AmikaPhoneUITests/Class/testMethod:

    - lead 1234abcd: why this compile ... probe: AmikaPhoneUITests/PairingUITests/testSettingsPairBridgeOpensTheScanner

Prints one -only-testing: argument per line, or nothing when the last line asks for no probe. The names go into an
xcodebuild command line, so a probe line with anything else in it is refused (exit 2) and nothing runs.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

NAME = re.compile(r"AmikaPhoneUITests/[A-Z][A-Za-z0-9]*(/test[A-Za-z0-9_]*)?")
MARK = "probe:"
MOST = 6


class Refused(ValueError):
    """A probe line that names something other than iPhone UI tests."""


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
            raise Refused(f"not an iPhone UI test name: {name!r} (AmikaPhoneUITests/Class[/testMethod])")
    return names


def main(argv: list[str]) -> int:
    try:
        names = probe_names(Path(argv[1]).read_text(encoding="utf-8"))
    except Refused as refused:
        print(f"probe refused: {refused}", file=sys.stderr)
        return 2
    for name in names:
        print(f"-only-testing:{name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
