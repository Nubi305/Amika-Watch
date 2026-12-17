#!/usr/bin/env python3
"""The legs compile.yml's apple job runs (ship-27), as JSON for its matrix.

    python3 .github/scripts/compile_legs.py <xcode> <next>     prints legs=[...] for $GITHUB_OUTPUT

<xcode> is the leg that decides the run (default 26: today's pick, on macos-15 as ci.yml). <next> is the newer Xcode
tried beside it, never failing the run (on macos-26: the image that carries the newest Xcodes; Xcode 27 needs Apple
silicon, which both images are). "none" or the same version as <xcode> drops the second leg. Empty (a push) gives
DEFAULT_NEXT: none while no image has Xcode 27 (Compile run 50003573099, docs/BUILD.md), like compile.yml's input
default. Once an image has it, set both to "27". A queued leg that GitHub cancels after 15 minutes fails the run
whatever continue-on-error says (Compile run 50010422080), so never default to an Xcode no image carries. A version is
a prefix select_xcode.sh takes (26, 27, 26.3). Standard library only.
"""
from __future__ import annotations

import json
import re
import sys

DEFAULT_XCODE = "26"
DEFAULT_NEXT = "none"  # "27" once a hosted image carries Xcode 27 (docs/BUILD.md)
VERSION = re.compile(r"^\d+(\.\d+){0,2}$")


def runner(version: str) -> str:
    """macos-15 for Xcode 26 and older (what every green build used), macos-26 from Xcode 27."""
    return "macos-26" if int(version.split(".")[0]) >= 27 else "macos-15"


def legs(xcode: str | None, after: str | None) -> list[dict]:
    xcode = (xcode or "").strip() or DEFAULT_XCODE
    after = (after or "").strip() or DEFAULT_NEXT
    if not VERSION.match(xcode):
        raise ValueError(f"xcode must look like 26 or 26.3, got {xcode!r}")
    out = [{"xcode": xcode, "runner": runner(xcode), "blocking": True}]
    if after.lower() != "none" and after != xcode:
        if not VERSION.match(after):
            raise ValueError(f"next must look like 27, 27.1 or none, got {after!r}")
        out.append({"xcode": after, "runner": runner(after), "blocking": False})
    return out


def main(argv: list[str]) -> int:
    args = (argv + ["", ""])[:2]
    try:
        print("legs=" + json.dumps(legs(*args), separators=(",", ":")))
    except ValueError as error:
        print(f"compile_legs.py: {error}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
