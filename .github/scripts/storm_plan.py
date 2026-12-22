#!/usr/bin/env python3
"""crash-storm: what a Stability run (.github/workflows/stability.yml) runs, on which app commit, with which seed.

- schedule (nightly): every job, on the commit the run is for, seed = the run's number.
- workflow_dispatch: the inputs `jobs` (comma list or "all"), `app_ref` (empty: the run's own commit), `seed`.
- push of docs/stability/REQUEST.md: its last line that starts with "run:", e.g.
      run: real-path app: 0123abcd seed: 27800
  `app:` and `seed:` are optional.

The harness (the Storm tests and scripts) always comes from the run's own commit; `app_ref` names the app code it is
laid over, so the same harness runs on the lead before a fix and on the fix's commit after it.

Writes `jobs`, `app_ref` and `seed` to $GITHUB_OUTPUT (stdout when unset) and prints one STORM-PLAN line.
"""
from __future__ import annotations

import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
JOBS = ("sanitizers", "core-sanitizers", "real-path", "product-bar", "release-screens", "monkey", "watch-monkey", "lifecycle",
        "soak")
REF = re.compile(r"^[A-Za-z0-9._/-]{1,200}$")


def parse_jobs(text: str) -> list[str]:
    words = [w.strip() for w in text.replace(" ", ",").split(",") if w.strip()]
    if not words or "all" in words:
        return list(JOBS)
    unknown = [w for w in words if w not in JOBS]
    if unknown:
        raise ValueError(f"unknown job(s): {', '.join(unknown)} (known: {', '.join(JOBS)})")
    return [j for j in JOBS if j in words]


def from_request(text: str) -> dict[str, str]:
    lines = [line.strip() for line in text.splitlines() if line.strip().startswith("run:")]
    if not lines:
        raise ValueError("no line starting with 'run:' in the request")
    fields = dict(re.findall(r"(run|app|seed):\s*(\S+)", lines[-1]))
    return {"jobs": fields.get("run", ""), "app_ref": fields.get("app", ""), "seed": fields.get("seed", "")}


def plan(event: str, env: dict[str, str], request: str = "") -> dict[str, str]:
    sha = env.get("GITHUB_SHA", "")
    if event == "workflow_dispatch":
        asked = {"jobs": env.get("INPUT_JOBS", "all"), "app_ref": env.get("INPUT_APP_REF", ""),
                 "seed": env.get("INPUT_SEED", "")}
    elif event == "push":
        asked = from_request(request)
    else:
        asked = {"jobs": "all", "app_ref": "", "seed": ""}
    app_ref = asked["app_ref"] or sha
    if not REF.match(app_ref) or app_ref.startswith("-"):
        raise ValueError("app_ref must be a commit or branch name")
    seed = asked["seed"] or env.get("GITHUB_RUN_NUMBER", "1")
    if not seed.isdigit():
        raise ValueError("seed must be a whole number")
    jobs = parse_jobs(asked["jobs"])
    return {"jobs": "," + ",".join(jobs) + ",", "app_ref": app_ref, "seed": seed}


def main() -> int:
    env = dict(os.environ)
    event = env.get("GITHUB_EVENT_NAME", "schedule")
    request_file = ROOT / "docs" / "stability" / "REQUEST.md"
    request = request_file.read_text() if event == "push" and request_file.exists() else ""
    try:
        result = plan(event, env, request)
    except ValueError as error:
        print(f"STORM-PLAN error: {error}")
        return 1
    out = env.get("GITHUB_OUTPUT")
    text = "".join(f"{k}={v}\n" for k, v in result.items())
    if out:
        with open(out, "a") as f:
            f.write(text)
    else:
        sys.stdout.write(text)
    print(f"STORM-PLAN jobs={result['jobs'].strip(',')} app={result['app_ref']} seed={result['seed']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
