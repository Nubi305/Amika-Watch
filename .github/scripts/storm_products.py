#!/usr/bin/env python3
"""release-gate: a Release build another Stability run already made of the same code, so it is not made again (a build
takes up to an hour of a shared Mac; the lead, 2026-12-22).

    storm_products.py find --harness SHA [--watch] [--control]     prints key=, run= (empty: build it here) for $GITHUB_OUTPUT

`key` names everything the build is made from: every tracked file of this checkout (the app commit with the harness laid
over it) except NOT_BUILT, the build job's own text in the harness's stability.yml, and Xcode's version. A run that
built it uploads its products as storm-release-products and an empty marker storm-products-<key> (and -watch when the
Watch's build is in them, -control when the crisis check's patched copy is, -watch-control for both). A marker counts only from this repository's own Stability runs (a fork's run can upload any
name), unexpired, whose products are still there. When GitHub cannot be asked, the answer is: build it here.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys

WORKFLOW = ".github/workflows/stability.yml"
PRODUCTS = "storm-release-products"
# Not in the products. The scripts that fetch or make the app's files are under .github/scripts, so only tests and
# the readers of logs are left out there.
NOT_BUILT = re.compile(r"^(docs/|memory/|\.context-librarian/|\.github/workflows/|\.github/scripts/(test_|storm_(?!late_)|testdata/|release_check|crash_reports))")


def run(*args: str) -> str:
    return subprocess.run(args, check=True, capture_output=True, text=True).stdout


def job_text(workflow: str, job: str = "release-build") -> str:
    """The job's lines, without its comments."""
    m = re.search(rf"^  {job}:\n(.*?)(?=^  [a-z][\w-]*:$|\Z)", workflow, re.MULTILINE | re.DOTALL)
    if not m:
        raise ValueError(f"no job {job}")
    return "\n".join(line for line in m[1].splitlines() if not line.lstrip().startswith("#"))


def key(files: str, workflow: str, xcode: str) -> str:
    """`files`: git ls-files -s."""
    kept = [line for line in files.splitlines() if not NOT_BUILT.match(line.split("\t", 1)[1])]
    return hashlib.sha256("\n".join([*kept, job_text(workflow), xcode]).encode()).hexdigest()[:24]


def reusable(repo: str, name: str, ask) -> str:
    """The newest run whose build carries the marker `name`, or ""."""
    found = ask(f"repos/{repo}/actions/artifacts?name={name}&per_page=20")["artifacts"]
    for marker in sorted(found, key=lambda a: a["created_at"], reverse=True):
        made_by = marker.get("workflow_run") or {}
        if marker["expired"] or marker["name"] != name or not made_by.get("id"):
            continue
        if made_by.get("head_repository_id") != made_by.get("repository_id"):
            continue
        if ask(f"repos/{repo}/actions/runs/{made_by['id']}")["path"].split("@")[0] != WORKFLOW:
            continue
        theirs = ask(f"repos/{repo}/actions/runs/{made_by['id']}/artifacts?name={PRODUCTS}&per_page=5")["artifacts"]
        if any(a["name"] == PRODUCTS and not a["expired"] for a in theirs):
            return str(made_by["id"])
    return ""


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("command", choices=("find",))
    ap.add_argument("--harness", required=True)
    ap.add_argument("--watch", action="store_true")
    ap.add_argument("--control", action="store_true")
    a = ap.parse_args(argv)
    made_of = key(run("git", "ls-files", "-s"), run("git", "show", f"{a.harness}:{WORKFLOW}"), run("xcodebuild", "-version"))
    name = f"storm-products-{made_of}" + ("-watch" if a.watch else "") + ("-control" if a.control else "")
    try:
        theirs = reusable(os.environ["GITHUB_REPOSITORY"], name, lambda path: json.loads(run("gh", "api", path)))
    except (subprocess.SubprocessError, OSError, ValueError, KeyError) as error:
        print(f"STORM-BUILD could not ask for another run's build ({type(error).__name__}): building here", file=sys.stderr)
        theirs = ""
    print(f"STORM-BUILD key={made_of} " + (f"the build of run {theirs} is used" if theirs else "no other run has built this: building here"),
          file=sys.stderr)
    print(f"key={made_of}\nrun={theirs}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
