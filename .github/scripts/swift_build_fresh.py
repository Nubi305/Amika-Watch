#!/usr/bin/env python3
"""Builds AmikaCore clean when a merge changed its sources since the last build in this folder.

An incremental Swift build carried across a merge has killed `swift test` with a corrupt heap ("Fatal glibc error:
malloc.c ... assertion failed", signal 6, no test named): three sessions met it on 2026-12-13, one of them twice in
a row on the same build folder, and none on a clean build; the address sanitizer over the whole suite on a clean
build found no memory error (F-build-103, F-ci-148). The rule was "remove AmikaCore/.build after a merge", by
hand, and a first check after a merge is when it is forgotten. So check_all.sh calls this before its first Swift
build:

  - AmikaCore/.build/built-at.txt names the commit the folder was last checked at;
  - when a merge commit lies between that commit and HEAD (or that commit is unknown, or is not behind HEAD) and
    the package's sources or manifest differ between the two, the build folder is removed;
  - a build folder with no such file is removed once (nothing says what it was built from);
  - then the file is written with HEAD.

Ordinary commits and edits since the last build keep the folder: the incremental build is right for those, as far
as anyone here has seen. A `swift test` run by hand after a merge is not covered: remove the folder yourself.

    python3 .github/scripts/swift_build_fresh.py [--package AmikaCore]
"""
from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
from pathlib import Path

WATCHED = ("Sources", "Package.swift", "Package.resolved")
STAMP = "built-at.txt"


def git(root: Path, *args: str) -> subprocess.CompletedProcess:
    return subprocess.run(["git", "-C", str(root), *args], capture_output=True, text=True)


def reason_to_clean(root: Path, package: str, last: str | None, has_build: bool) -> str | None:
    """Why the build folder must go, or None to keep it."""
    if not has_build:
        return None
    if last is None:
        return "the build folder does not say which commit it was built at"
    if git(root, "cat-file", "-e", f"{last}^{{commit}}").returncode != 0:
        return f"the build folder was built at {last[:8]}, a commit this clone does not have"
    paths = [f"{package}/{name}" for name in WATCHED]
    if git(root, "diff", "--quiet", last, "HEAD", "--", *paths).returncode == 0:
        return None
    if git(root, "merge-base", "--is-ancestor", last, "HEAD").returncode != 0:
        return f"the build folder was built at {last[:8]}, which is not behind HEAD, and the package's sources differ"
    if git(root, "rev-list", "--merges", "--max-count=1", f"{last}..HEAD").stdout.strip():
        return f"a merge since {last[:8]} changed the package's sources"
    return None


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--package", default="AmikaCore")
    parser.add_argument("--root", default=str(Path(__file__).resolve().parents[2]))
    args = parser.parse_args(argv[1:])
    root = Path(args.root)
    head = git(root, "rev-parse", "HEAD").stdout.strip()
    if not head:
        print("swift_build_fresh: not a git checkout, nothing done")
        return 0
    build = root / args.package / ".build"
    stamp = build / STAMP
    last = stamp.read_text(encoding="utf-8").strip() if stamp.is_file() else None
    why = reason_to_clean(root, args.package, last or None, build.is_dir())
    if why:
        shutil.rmtree(build)
        print(f"swift_build_fresh: removed {args.package}/.build ({why}); the next build is a clean one")
    else:
        print(f"swift_build_fresh: {args.package}/.build kept")
    build.mkdir(parents=True, exist_ok=True)
    stamp.write_text(head + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
